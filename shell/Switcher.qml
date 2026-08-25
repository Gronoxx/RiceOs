// Alternador de janelas do Alt+Tab.
//
// O Hyprland tem `cyclenext`, que troca o foco e nada mais: voce aperta Alt+Tab
// as cegas e descobre onde parou depois. No Windows e no macOS o Alt+Tab mostra
// um painel com TUDO que esta aberto, qual janela voce pegaria se soltasse
// agora, e em que ordem elas estao — e' isso que faz o atalho ser navegavel em
// vez de adivinhacao.
//
// ── COMO AS TECLAS CHEGAM AQUI ───────────────────────────────────────────────
// Nao por `qs ipc call`. Cada chamada daquelas sobe um processo novo, e pagar
// isso a cada toque no Tab daria um atraso visivel no unico atalho que precisa
// ser instantaneo.
//
// Em vez disso o shell REGISTRA atalhos globais pelo protocolo
// hyprland-global-shortcuts, e o hyprland.lua os aciona com `hl.dsp.global`. A
// tecla vai direto do compositor para este processo, sem intermediario.
//
// ── COMO SE CONFIRMA ─────────────────────────────────────────────────────────
// Soltando o Alt — que no hyprland.lua e' um bind com `release = true` na
// propria tecla Alt_L. E' o gesto que a mao ja conhece: segura Alt, bate Tab
// quantas vezes quiser, solta para escolher.
//
// O `guarda` e' rede de seguranca: se o bind de soltura falhar por qualquer
// motivo, o painel confirma sozinho em vez de ficar preso na tela para sempre.
// Cinco segundos e' longo o bastante para nao atrapalhar quem esta decidindo.
//
// ── POR QUE A LISTA VEM DO hyprctl E NAO DO Hyprland.toplevels ───────────────
// Porque precisamos do `focusHistoryID`, que e' a ordem de uso recente — 0 e' a
// janela atual, 1 e' a anterior, e assim por diante. E' ele que faz um Alt+Tab
// solitario alternar entre as DUAS ultimas janelas, como em qualquer sistema.
// O modelo do Quickshell nao expoe esse campo; o `hyprctl clients -j` expoe.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    property bool  aberto: false
    property int   indice: 0
    property var   lista: []

    // ── A CORRIDA QUE ESTES DOIS RESOLVEM ────────────────────────────────────
    // Montar a lista exige perguntar ao `hyprctl clients`, o que e' ASSINCRONO
    // (uns 30ms). Um toque rapido em Alt+Tab solta o Alt antes disso: a
    // confirmacao chegava com o painel ainda fechado, saia pela guarda, e o
    // painel abria DEPOIS e ficava na tela ate' o temporizador de 5s. Do lado
    // de quem usa: "solto o Alt e ele nao troca de janela".
    //
    // Medido em 25/08/2026 com injecao de tecla: num gesto instantaneo o log
    // registrava `andar` e `coletou`, e `confirmar` nao aparecia nunca.
    //
    // `sessao` marca que uma troca comecou — vale desde a PRIMEIRA tecla, antes
    // de qualquer resposta. `confirmarPendente` guarda um Alt que subiu cedo
    // demais, para o coletor executa-lo assim que a lista existir.
    property bool sessao: false
    property bool confirmarPendente: false

    // ── PRE-CARGA ────────────────────────────────────────────────────────────
    // Perguntar ao `hyprctl clients` custa uns 30ms. No caminho critico do
    // Alt+Tab isso e' o suficiente para a confirmacao chegar antes da lista e
    // o painel ficar preso na tela — "dou um alt+tab rapido e ele trava".
    //
    // Entao a lista e' refeita ANTES de voce precisar dela: toda vez que o foco
    // muda, o que e' exatamente quando a ordem de uso recente muda. Quando o
    // Alt+Tab chega, a resposta ja esta na memoria e o painel abre no mesmo
    // quadro.
    property var cache: []

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { refresco.restart(); }
    }

    Timer {
        id: refresco
        // Curto, so' para nao disparar tres coletas quando o foco pula duas
        // vezes seguidas (o que acontece ao fechar uma janela).
        interval: 120
        onTriggered: root.coletar()
    }

    Component.onCompleted: root.coletar()

    function coletar() {
        // `running = true` num Process vivo e' no-op silencioso: sem este
        // ciclo, uma coleta em andamento faria a proxima sumir.
        coleta.running = false;
        coleta.running = true;
    }

    readonly property var atual: (root.indice >= 0 && root.indice < root.lista.length)
                                 ? root.lista[root.indice] : null

    // ── CLASSE DA JANELA -> ICONE ────────────────────────────────────────────
    // O mapa e' montado a partir de `startupClass` (o StartupWMClass do arquivo
    // .desktop), com acesso DECLARATIVO a `DesktopEntries.applications`.
    //
    // O "declarativo" nao e' estilo, e' o que faz funcionar. O
    // `DesktopEntries` do Quickshell carrega sob demanda: enquanto ninguem se
    // liga a `applications`, a lista fica VAZIA e qualquer
    // `heuristicLookup(...)` chamado de dentro de uma funcao devolve nulo.
    //
    // Foi o que me enganou em 25/08/2026: o icone do Zen saia como engrenagem
    // generica e eu conclui que o `heuristicLookup` estava quebrado. Nao esta.
    // Verificado com uma sonda isolada, fora deste projeto: com um binding
    // declarativo forcando a carga (57 entradas indexadas),
    // `heuristicLookup("zen")` devolve `icon=zen-browser` certinho. O bug era
    // meu, consultando um modelo que ainda nao existia.
    //
    // Este mapa resolve porque ele proprio e' o binding que forca a carga.
    readonly property var mapaIcones: {
        const m = {};
        const apps = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        for (const a of apps) {
            if (a && a.startupClass && a.icon)
                m[String(a.startupClass).toLowerCase()] = a.icon;
        }
        return m;
    }

    function icone(cls) {
        if (!cls) return "application-x-executable";
        const achado = root.mapaIcones[String(cls).toLowerCase()];
        // Sem correspondencia, tenta a propria classe como nome de icone — e'
        // o caso do Ghostty e de boa parte dos aplicativos com id reverso.
        return achado ? achado : cls;
    }

    // ── atalhos globais ──────────────────────────────────────────────────────
    // ── COMO SE CONFIRMA (medido, nao suposto) ───────────────────────────────
    // A ideia original era confirmar ao soltar o ALT, como no macOS. Nao da':
    //
    //   · `hl.bind("ALT + Alt_L", ..., { release = true })` nunca dispara — no
    //     instante em que o Alt sobe, o modificador ja saiu do estado e a
    //     mascara nao casa.
    //   · `hl.bind("Alt_L", ..., { release = true })` dispara de vez em quando:
    //     medido com injecao de tecla, ZERO em cinco gestos sem
    //     `non_consuming`, e cerca de um em tres com ele.
    //   · o sinal `released` do proprio atalho global e' confiavel, mas ele seg
    //     ue o TAB, nao o Alt: contado antes e depois de cada evento, ele sobe
    //     ao soltar o Tab e nao se mexe ao soltar o Alt.
    //
    // Entao a confirmacao acontece um pouco depois de voce SOLTAR O TAB — que
    // e', alias, como o Gustavo descreveu o gesto. O `assenta` da' a janela
    // para encadear: bater Tab varias vezes seguidas cancela e reagenda, e a
    // troca so' acontece quando voce para.
    GlobalShortcut {
        appid: "quickshell"; name: "switchNext"
        onPressed:  { assenta.stop(); root.andar(1); }
        onReleased: assenta.restart()
    }
    GlobalShortcut {
        appid: "quickshell"; name: "switchPrev"
        onPressed:  { assenta.stop(); root.andar(-1); }
        onReleased: assenta.restart()
    }
    GlobalShortcut { appid: "quickshell"; name: "switchCancel"; onPressed: root.fechar() }

    Timer {
        id: assenta
        // 220ms. Comecou em 400 e ficou lento de sentir — "demora muito para
        // trocar". O piso e' o intervalo entre duas batidas de Tab de quem
        // esta encadeando: abaixo disso ele confirmaria no meio do caminho.
        // 220 cobre uma batida confortavel e ja parece imediato.
        interval: 220
        onTriggered: root.confirmar()
    }

    Timer {
        id: guarda
        interval: 5000
        onTriggered: root.confirmar()
    }

    // Se uma sessao comecar e a lista nunca chegar, isto a desfaz. Sem ele,
    // `sessao` ficaria presa em true e TODO Alt+Tab seguinte seria ignorado.
    Timer {
        id: socorro
        interval: 1500
        onTriggered: if (!root.aberto) root.fechar()
    }

    // Despacho pela IPC do proprio Quickshell, e nao por um `hyprctl` externo.
    //
    // A primeira versao subia um Process a cada confirmacao. O log mostrava o
    // alvo certo e o foco NAO mudava — dois toques seguidos no Alt+Tab e a
    // janela continuava a mesma. Um Process reaproveitado engole o segundo
    // pedido quando o primeiro ainda esta vivo, e a corrida entre eles era
    // invisivel. `Hyprland.dispatch` fala pelo socket que o shell ja mantem
    // aberto: sem processo, sem corrida, sem PATH. E' o que o TaskBar.qml usa.
    function despachar(cmd) {
        Hyprland.dispatch(cmd);
    }

    // ── coleta ───────────────────────────────────────────────────────────────
    Process {
        id: coleta
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let bruto = [];
                try { bruto = JSON.parse(text); } catch (e) { return; }

                const wsAtual = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1;
                const uteis = [];
                for (const c of bruto) {
                    if (!c.mapped) continue;
                    const nome = c.workspace ? (c.workspace.name || "") : "";
                    // Esta area de trabalho, MAIS as janelas que o botao de
                    // recolher mandou para as gavetas `special:min-*`: elas
                    // estao abertas e o usuario espera encontra-las aqui, como
                    // o macOS mostra as minimizadas. Escolher uma dispara o
                    // Minimize.qml, que a devolve ao lugar de origem.
                    const daArea = c.workspace && c.workspace.id === wsAtual;
                    const recolhida = nome.indexOf("special:min-") === 0;
                    if (!daArea && !recolhida) continue;
                    uteis.push({
                        address: c.address,
                        cls: c.initialClass || c.class || "",
                        title: c.title || (c.initialClass || "janela"),
                        fh: (c.focusHistoryID === undefined ? 99 : c.focusHistoryID),
                        recolhida: recolhida
                    });
                }
                // 0 = janela atual, 1 = anterior. Sem isto o Alt+Tab andaria na
                // ordem em que as janelas foram abertas, que nao e' util.
                uteis.sort(function (a, b) { return a.fh - b.fh; });

                root.cache = uteis;

                // Coleta de rotina (pre-carga): so' guarda e sai.
                if (!root.sessao) return;
                if (root.aberto) return;

                root.lista = uteis;
                if (uteis.length === 0) { root.fechar(); return; }

                // pedido < 0 veio de Shift+Tab: comeca pelo FIM da lista.
                root.indice = root.pedido < 0
                    ? uteis.length - 1
                    : Math.min(root.pedido, uteis.length - 1);
                socorro.stop();
                root.aberto = true;
                guarda.restart();
                if (root.confirmarPendente) {
                    root.confirmarPendente = false;
                    root.confirmar();
                }
            }
        }
    }

    // Para onde ir assim que a lista chegar (a coleta e' assincrona).
    property int pedido: 1

    function andar(passo) {
        if (!root.aberto) {
            // Primeira batida: 1 com Tab (a janela anterior, como em qualquer
            // sistema), ultima da lista com Shift+Tab.
            root.sessao = true;
            root.confirmarPendente = false;
            root.pedido = passo > 0 ? 1 : -1;

            if (root.cache.length > 0) {
                // Caminho normal: abre AGORA, com o que ja esta na memoria.
                root.lista = root.cache;
                root.indice = root.pedido < 0
                    ? root.cache.length - 1
                    : Math.min(root.pedido, root.cache.length - 1);
                root.aberto = true;
                guarda.restart();
            } else {
                // Primeiro uso da sessao grafica: espera a coleta.
                root.coletar();
                socorro.restart();
            }
            return;
        }
        const n = root.lista.length;
        if (n === 0) return;
        root.indice = ((root.indice + passo) % n + n) % n;
        guarda.restart();
    }

    function confirmar() {
        if (!root.sessao) return;
        if (!root.aberto) {
            // A lista ainda esta a caminho. Nao da' para escolher o que nao
            // existe: deixa marcado e o coletor confirma na chegada.
            root.confirmarPendente = true;
            return;
        }
        guarda.stop();
        assenta.stop();
        socorro.stop();
        const alvo = root.atual;
        root.aberto = false;
        root.sessao = false;
        root.confirmarPendente = false;
        if (alvo) root.despachar("hl.dsp.focus({ window = [[address:" + alvo.address + "]] })");
    }

    function fechar() {
        guarda.stop();
        assenta.stop();
        socorro.stop();
        root.aberto = false;
        root.sessao = false;
        root.confirmarPendente = false;
    }

    // ── o painel ─────────────────────────────────────────────────────────────
    PanelWindow {
        visible: root.aberto
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        // O namespace comeca com "quickshell" de proposito: e' o que casa com o
        // layer_rule de blur no hyprland.lua.
        WlrLayershell.namespace: "quickshell-switcher"
        WlrLayershell.layer: WlrLayer.Overlay
        // SEM foco de teclado: se este painel pegasse o teclado, o proprio
        // Alt+Tab pararia de chegar ao compositor e o alternador travaria no
        // primeiro item.
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // ── MASCARA DE ENTRADA VAZIA — NAO REMOVA ────────────────────────────
        // Esta janela cobre a TELA INTEIRA para poder centralizar o painel. Uma
        // superficie de camada absorve o ponteiro em toda a sua area, mesmo
        // sendo transparente e sem nenhum MouseArea. Sem esta mascara, enquanto
        // o painel estiver aberto NENHUM clique funciona em lugar nenhum — nem
        // nas janelas, nem no dock, nem nos outros botoes da barra.
        //
        // Foi o que aconteceu em 25/08/2026: com o alternador travando aberto,
        // o botao de aplicativos "nao funcionava" em alguns testes e funcionava
        // em outros, conforme o painel estivesse na tela ou nao.
        //
        // O ThemeTransition.qml ja carregava a mesma linha pelo mesmo motivo; eu
        // reaprendi do jeito caro.
        mask: Region {}

        Rectangle {
            id: painel
            anchors.centerIn: parent

            readonly property int celula: 84
            readonly property int margem: 22

            implicitWidth:  Math.max(400, root.lista.length * painel.celula + painel.margem * 2)
            implicitHeight: painel.celula + painel.margem * 2 + 34

            radius: Theme.radius + 8
            color: Theme.glass(Theme.bgAlt, 1.35)
            border.width: 1
            border.color: Theme.alpha(Theme.border, 0.7)

            opacity: root.aberto ? 1 : 0
            scale:   root.aberto ? 1 : 0.94
            Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on scale   { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

            // Realce que desliza entre os itens, em vez de piscar de um para o
            // outro: e' o que deixa claro para onde voce esta indo.
            Rectangle {
                id: realce
                width: painel.celula
                height: painel.celula
                radius: Theme.radius + 2
                color: Theme.alpha(Theme.accent, 0.22)
                border.width: 1
                border.color: Theme.alpha(Theme.accent, 0.55)
                y: painel.margem
                x: painel.margem + root.indice * painel.celula
                visible: root.lista.length > 0
                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            }

            Row {
                id: fila
                x: painel.margem
                y: painel.margem

                Repeater {
                    model: root.lista

                    delegate: Item {
                        required property var modelData
                        required property int index

                        width: painel.celula
                        height: painel.celula

                        Image {
                            anchors.centerIn: parent
                            width: 52; height: 52
                            sourceSize.width: 52; sourceSize.height: 52
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            source: Quickshell.iconPath(root.icone(modelData.cls),
                                                        "application-x-executable")
                            opacity: index === root.indice ? 1 : 0.62
                            Behavior on opacity { NumberAnimation { duration: 130 } }
                        }

                        // Ponto embaixo do icone quando a janela esta recolhida
                        // numa gaveta: escolher aqui a traz de volta.
                        Rectangle {
                            visible: modelData.recolhida
                            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                            anchors.bottomMargin: 6
                            width: 5; height: 5; radius: 2.5
                            color: Theme.warning
                        }
                    }
                }
            }

            Text {
                anchors {
                    left: parent.left; right: parent.right
                    bottom: parent.bottom; bottomMargin: 12
                    leftMargin: 16; rightMargin: 16
                }
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
                text: root.atual ? root.atual.title : ""
                color: Theme.fg
                font.family: Theme.fontUI
                font.pixelSize: 13
            }
        }
    }
}

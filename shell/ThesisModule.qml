// Decisões abertas da tese, na barra.
//
// O `thesis.json` é regenerado a cada 30 minutos pelo `rice-thesis.timer`, mas
// até agora nada o lia — o arquivo era gerado para um consumidor que não
// existia. Este é o consumidor.
//
// A informação que importa não é a contagem: é há quanto tempo ela não muda. O
// gargalo medido foram decisões paradas por meses, e um número que só cresce em
// silêncio não avisa nada. Daí as modulações abaixo — crítica, prazo vencido,
// prazo próximo — que tiram o módulo do repouso quando há algo a fazer.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

// Item externo em vez de RowLayout na raiz: o MouseArea e o balão de dica
// precisam de anchors, e ancorar dentro de um layout é comportamento
// indefinido no Qt Quick. Mesmo motivo do SysMon.
Item {
    id: root

    property var dados: null

    readonly property int  abertas:  root.dados ? (root.dados.decisoes.abertas || 0) : 0
    readonly property int  criticas: root.dados ? (root.dados.decisoes.criticas_abertas || 0) : 0
    readonly property var  vencidos: root.dados ? (root.dados.vencidos || []) : []
    readonly property var  proximo:  root.dados ? root.dados.proximo_prazo : null
    readonly property bool falhou:   root.dados ? (root.dados.ok === false
                                                   || (root.dados.erros || []).length > 0) : false

    // O gerador roda de 30 em 30 minutos. Passou de 90, ele parou — e um número
    // congelado que parece atual é pior que número nenhum.
    readonly property bool obsoleto: {
        if (!root.dados || !root.dados.gerado_em) return false;
        const t = Date.parse(root.dados.gerado_em);
        if (isNaN(t)) return false;
        return (Date.now() - t) > 90 * 60 * 1000;
    }

    readonly property bool alerta: root.falhou || root.vencidos.length > 0

    // Quem decide se a peça aparece é a cápsula que a contém, olhando
    // `dados`. Ter um `visible` aqui TAMBÉM criava dois pontos de decisão
    // encadeados, e o RowLayout da cápsula — que ignora filho invisível —
    // ficava com largura zero mesmo depois de os dados chegarem.
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    // ── leitura ─────────────────────────────────────────────────────────────
    FileView {
        id: arquivo
        path: Quickshell.env("HOME") + "/.config/rice/thesis.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.interpretar(text())
        onLoadFailed: root.dados = null
    }

    // O `gerar.py` escreve num `.tmp` e faz `replace()` — rename atômico, que
    // cria um INODE NOVO. O QFileSystemWatcher segue o inode antigo e para de
    // notificar depois da primeira troca. Por isso este Timer existe, e por
    // isso ele NÃO é redundante com `watchChanges`: sem ele o número congela
    // após a primeira regeneração.
    //
    // (O Theme.qml não precisa disso porque o `rice` usa `write_text()`, que
    // reescreve o mesmo inode.)
    Timer {
        interval: 120000
        running: true
        repeat: true
        onTriggered: arquivo.reload()
    }

    function interpretar(bruto) {
        try {
            const d = JSON.parse(bruto);
            root.dados = (d && d.decisoes) ? d : null;
        } catch (e) {
            root.dados = null;
        }
    }

    // O texto da dica vive numa propriedade, não dentro do balão, por dois
    // motivos: é binding (reavalia sozinho quando os dados mudam, o que uma
    // função não faria) e fica acessível de fora — a bancada do preview.qml
    // exibe exatamente este texto, sem duplicar a lógica.
    readonly property string dica: {
        if (!root.dados) return "tese · sem dados";
        const d = root.dados;
        const linhas = [];

        linhas.push("tese · " + d.decisoes.abertas + " abertas · "
                    + d.decisoes.fechadas + " fechadas");

        const p = d.decisoes.por_prioridade || {};
        const prio = [];
        if (p.CRITICAL) prio.push(p.CRITICAL + " CRITICAL");
        if (p.HIGH)     prio.push(p.HIGH + " HIGH");
        if (prio.length) linhas.push(prio.join(" · "));

        for (const v of root.vencidos)
            linhas.push("VENCIDO " + v.id + " há " + Math.abs(v.dias) + " dias");

        if (d.proximo_prazo)
            linhas.push("próximo: " + d.proximo_prazo.sigla + " em "
                        + d.proximo_prazo.dias + "d (" + d.proximo_prazo.data + ")");

        if (d.candidaturas)
            linhas.push("candidaturas: " + d.candidaturas.abertas + " abertas · "
                        + d.candidaturas.enviadas + " enviada(s)");

        if (d.sessao && d.sessao.idade_dias !== null && d.sessao.idade_dias !== undefined)
            linhas.push("última sessão: "
                        + (d.sessao.idade_dias === 0 ? "hoje"
                           : d.sessao.idade_dias === 1 ? "ontem"
                           : "há " + d.sessao.idade_dias + " dias"));

        if (root.falhou)
            linhas.push("ERRO ao gerar: " + (d.erros || []).join("; "));
        else if (root.obsoleto)
            linhas.push("dados desatualizados — o gerador parou");

        linhas.push("clique abre pendências · direito abre prazos");
        return linhas.join("\n");
    }

    // ── ações ───────────────────────────────────────────────────────────────
    // Byte a byte o mesmo comando do Super+P (hyprland.lua): mesma tecla, mesmo
    // alvo, outro dedo. Se um dia mudar lá, muda aqui junto.
    Process {
        id: verPendencias
        command: ["ghostty", "-e", "sh", "-c", "tese pendencias; read"]
    }
    Process {
        id: verPrazos
        command: ["ghostty", "-e", "sh", "-c", "tese prazos; read"]
    }

    // ── vista ───────────────────────────────────────────────────────────────
    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Text {
            text: root.falhou ? "󰀦" : "󰄱"
            color: root.alerta ? Theme.error : Theme.fgFaint
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            Behavior on color { ColorAnimation { duration: 300 } }

            // Pulso lento de propósito: numa barra que fica horas na tela, o
            // pulso rápido vira ansiedade e o olho aprende a ignorar. 2,4s lê
            // como respiração, e ainda assim puxa a atenção.
            SequentialAnimation on opacity {
                running: root.vencidos.length > 0
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 0.55; duration: 1200; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.00; duration: 1200; easing.type: Easing.InOutSine }
            }
        }

        Text {
            text: root.abertas
            color: root.obsoleto ? Theme.fgFaint : Theme.fgDim
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSize - 1
            font.weight: Font.DemiBold
            Behavior on color { ColorAnimation { duration: 300 } }
        }

        // Contagem regressiva só aparece quando é acionável. Duas semanas é o
        // ponto em que ainda dá para fazer algo a respeito.
        Text {
            visible: root.proximo && root.proximo.dias !== undefined
                     && root.proximo.dias >= 0 && root.proximo.dias <= 14
            text: "· " + (root.proximo ? root.proximo.dias : 0) + "d"
            color: Theme.warning
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSize - 2
        }

        // Marcador de decisão crítica. A opacidade cai a zero mas o espaço
        // fica reservado, senão a barra inteira desloca quando ele aparece.
        Rectangle {
            implicitWidth: 5
            implicitHeight: 5
            radius: 2.5
            color: Theme.error
            opacity: root.criticas > 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouseEvent => {
            if (mouseEvent.button === Qt.RightButton) verPrazos.running = true;
            else verPendencias.running = true;
        }
    }

    ToolTipBubble {
        visible: mouse.containsMouse
        maxWidth: 320
        text: root.dica
    }
}

// Wallpaper: shader GLSL rodando na GPU, nas cores do tema ativo.
//
// Nao e' uma imagem — e' codigo desenhando em tempo real. Trocar de tema nao
// troca um arquivo: o shader recebe as cores novas e o proprio campo muda de
// cor, enquanto o padrao continua se movendo.
//
// Reage a duas coisas:
//   AUDIO  o pico real do que esta tocando (PwNodePeakMonitor)
//   MOUSE  a posicao do cursor deforma o campo
//
// E para de renderizar quando ha janela em tela cheia — jogo e video ficam
// com a GPU inteira.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick

PanelWindow {
    id: wallpaper

    required property var modelData
    screen: wallpaper.modelData

    anchors { top: true; bottom: true; left: true; right: true }

    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: Theme.bg

    WlrLayershell.namespace: "quickshell-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // ── pausa automatica ─────────────────────────────────────────────────
    // Sem isto, o shader disputaria GPU com o jogo em tela cheia — que e'
    // exatamente quando ninguem esta olhando para o fundo.
    //
    // A tela cheia cobre o caso obvio, mas nao o jogo em janela nem uma
    // renderizacao pesada em segundo plano. Para esses vale a carga medida:
    // `SysStats.gpuOcupada` ja' vem com histerese de 70/55 e contagem em
    // amostras, entao nao pisca no limiar.
    //
    // Honestidade sobre a economia: com o teto de 30fps o shader ja' custa
    // apenas 3-7% de GPU, entao isto economiza pouco. O ganho maior foi outro —
    // mover a leitura para um singleton acabou com o `nvidia-smi` duplicado por
    // monitor, que existia porque a barra e' instanciada uma vez por tela.
    readonly property bool occluded: {
        if (SysStats.gpuOcupada) return true;
        if (!Hyprland.focusedWorkspace) return false;
        return Hyprland.focusedWorkspace.hasFullscreen;
    }
    readonly property bool active: !wallpaper.occluded && wallpaper.visible

    // ── audio ────────────────────────────────────────────────────────────
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    PwNodePeakMonitor {
        id: peakMonitor
        node: Pipewire.defaultAudioSink
        enabled: wallpaper.active
    }

    // O pico bruto treme demais para mover um fundo. Guardamos dois
    // envelopes: um rapido (batida) e um lento (energia sustentada, que serve
    // de aproximacao de grave sem precisar de FFT).
    property real audioFast: 0
    property real audioSlow: 0

    Timer {
        interval: 16          // ~60Hz: o envelope amostra mais rapido que o shader
                              // desenha (30 fps), para nao perder picos curtos
        running: wallpaper.active
        repeat: true
        onTriggered: {
            const p = Math.min(1, peakMonitor.peak * 1.5);
            wallpaper.audioFast = p > wallpaper.audioFast
                ? p                                        // ataque instantaneo
                : wallpaper.audioFast * 0.90;              // decaimento suave
            wallpaper.audioSlow = wallpaper.audioSlow * 0.96 + p * 0.04;
        }
    }

    // ── tempo ────────────────────────────────────────────────────────────
    // O shader NAO precisa dos 120 Hz do monitor. Um campo ambiente a 30 fps
    // e' indistinguivel a olho nu e custa um terco da GPU — o que importa numa
    // 1660 SUPER que tambem carrega o modelo do Jarvis.
    //
    // As JANELAS continuam animando a 120 Hz: isso aqui so' governa a taxa em
    // que o fundo e' redesenhado.
    readonly property int fpsTarget: 30
    property real elapsed: 0

    Timer {
        interval: Math.round(1000 / wallpaper.fpsTarget)
        running: wallpaper.active
        repeat: true
        onTriggered: wallpaper.elapsed += interval
    }

    // ── mouse ────────────────────────────────────────────────────────────
    // O cursor e' seguido sem capturar cliques: o wallpaper nunca deve roubar
    // interacao das janelas.
    property real mouseX: 0.5
    property real mouseY: 0.5

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        propagateComposedEvents: true
        onPositionChanged: mouseEvent => {
            wallpaper.mouseX = mouseEvent.x / Math.max(1, wallpaper.width);
            wallpaper.mouseY = 1.0 - mouseEvent.y / Math.max(1, wallpaper.height);
        }
    }

    // ── cores do tema, em linear float para o shader ──────────────────────
    function shaderColor(index, fallback) {
        const cs = Theme.shaderColors;
        if (cs && cs.length > index && cs[index].length >= 3)
            return Qt.vector4d(cs[index][0], cs[index][1], cs[index][2], 1.0);
        return Qt.vector4d(fallback.r, fallback.g, fallback.b, 1.0);
    }

    // ── arte do personagem (opcional) ────────────────────────────────────
    // Enquanto o PNG nao existir, a imagem fica vazia e `artAmount` em 0 —
    // o tema roda so' com o shader e a paleta, sem quebrar. A silhueta entra
    // sozinha assim que o arquivo aparecer em ~/.rice/art/.
    Image {
        id: artImage
        visible: false
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        source: Theme.artFile.length > 0
                ? "file://" + Quickshell.env("HOME") + "/.rice/" + Theme.artFile
                : ""
    }

    // ── o shader ─────────────────────────────────────────────────────────
    ShaderEffect {
        id: field
        anchors.fill: parent
        visible: wallpaper.active

        readonly property string shaderDir:
            Quickshell.env("HOME") + "/.rice/shell/shaders/compiled/"

        fragmentShader: "file://" + shaderDir + Theme.shaderName + ".frag.qsb"

        // As propriedades abaixo casam por NOME com o bloco uniform declarado
        // em shaders/lib/header.glsl. Renomear uma aqui exige renomear la.
        property real time:       wallpaper.elapsed / 1000.0
        property real speed:      Theme.shaderSpeed
        property real warp:       Theme.shaderWarp
        property real audioReact: Theme.shaderReact

        property real audio:      wallpaper.audioFast
        property real audioBass:  wallpaper.audioSlow
        property real themeMix:   0.0

        property vector2d resolution: Qt.vector2d(field.width, field.height)
        property vector2d mouse:      Qt.vector2d(wallpaper.mouseX, wallpaper.mouseY)

        property vector4d c0: wallpaper.shaderColor(0, Theme.bg)
        property vector4d c1: wallpaper.shaderColor(1, Theme.surface)
        property vector4d c2: wallpaper.shaderColor(2, Theme.accent)
        property vector4d c3: wallpaper.shaderColor(3, Theme.accent2)
        property vector4d c4: wallpaper.shaderColor(4, Theme.accent3)

        // Silhueta do personagem. Os temas de paleta nao usam, mas o sampler
        // esta declarado no header GLSL compartilhado, entao precisa existir
        // aqui — senao o Qt reclama de uniform sem correspondencia.
        property variant artTexture: artImage
        property real artAmount: artImage.status === Image.Ready ? 1.0 : 0.0

        // Ao trocar de tema o shader pode mudar de arquivo; um fade curto
        // evita o corte seco entre dois campos diferentes.
        opacity: 1
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.InOutQuad } }
    }

    // Fundo solido por tras do shader: garante que nunca se veja "buraco"
    // durante a troca de shader ou enquanto o .qsb carrega.
    Rectangle {
        anchors.fill: parent
        z: -1
        color: Theme.bg
        Behavior on color { ColorAnimation { duration: Theme.transition } }
    }
}

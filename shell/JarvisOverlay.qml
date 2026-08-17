// Overlay do Jarvis.
//
// Conversa direto com o socket do servico — sem passar por processo externo,
// entao a resposta aparece token a token conforme o agente decide.
//
// Aberto por Super+A (o hyprland.lua chama `qs ipc call jarvis toggle`).
// Esc fecha. Enter envia. Quando o agente propoe uma acao de escrita, o
// overlay mostra o comando exato e espera Enter ou Esc — a mesma decisao que
// o `jarvis --sim` faz no terminal.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    property bool open: false
    property bool busy: false
    property string answer: ""
    property string activity: ""
    property string confirmPreview: ""
    property bool awaitingConfirm: false

    function toggle() { root.open = !root.open; }
    function show() { root.open = true; }
    function hide() {
        root.open = false;
        root.awaitingConfirm = false;
        root.busy = false;
    }

    // O Hyprland chama isto pelo atalho.
    IpcHandler {
        target: "jarvis"
        function toggle(): void { root.toggle(); }
        function show(): void { root.show(); }
        function hide(): void { root.hide(); }
    }

    // ── socket ───────────────────────────────────────────────────────────
    Socket {
        id: sock
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/jarvis.sock"
        connected: root.open

        parser: SplitParser {
            splitMarker: "\n"
            onRead: line => root.handleEvent(line)
        }
    }

    function send(payload) {
        if (!sock.connected) {
            root.answer = "o servico do Jarvis nao esta no ar.\n"
                        + "ligue com:  systemctl --user start jarvis";
            root.busy = false;
            return;
        }
        sock.write(JSON.stringify(payload) + "\n");
        sock.flush();
    }

    function ask(text) {
        if (!text || text.length === 0) return;
        root.answer = "";
        root.activity = "";
        root.confirmPreview = "";
        root.awaitingConfirm = false;
        root.busy = true;
        send({ cmd: "ask", text: text });
    }

    function handleEvent(line) {
        let e;
        try { e = JSON.parse(line); } catch (err) { return; }

        switch (e.kind) {
        case "tool":
            root.activity = e.text || "";
            break;
        case "confirm":
            root.confirmPreview = e.preview || "";
            root.awaitingConfirm = true;
            root.busy = false;
            root.activity = "";
            break;
        case "text":
            root.answer = (root.answer.length > 0 ? root.answer + "\n" : "") + (e.text || "");
            break;
        case "error":
            root.answer = e.text || "algo deu errado";
            root.busy = false;
            break;
        case "done":
            root.busy = false;
            root.activity = "";
            break;
        }
    }

    function respond(approved) {
        root.awaitingConfirm = false;
        root.busy = true;
        root.confirmPreview = "";
        send({ cmd: "confirm", approved: approved });
    }

    // ── janela ───────────────────────────────────────────────────────────
    PanelWindow {
        id: window
        visible: root.open

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "quickshell-jarvis"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // Escurece o fundo o suficiente para o olho ir ao overlay, sem
        // esconder o que esta atras.
        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.bgAlt, 0.45)
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }

            MouseArea {
                anchors.fill: parent
                onClicked: root.hide()
            }
        }

        Rectangle {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.22
            width: Math.min(680, parent.width - 80)
            implicitHeight: body.implicitHeight + 30
            radius: Theme.radius + 4
            color: Theme.glass(Theme.surface, 1.12)
            border.width: 1
            border.color: Theme.alpha(Theme.borderFocus, 0.55)

            transform: Translate { id: rise; y: root.open ? 0 : 18 }
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: body
                anchors.fill: parent
                anchors.margins: 15
                spacing: 12

                // ── entrada ──────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "󰧑"
                        color: root.busy ? Theme.accent : Theme.fgDim
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize + 5
                        Behavior on color { ColorAnimation { duration: 200 } }

                        SequentialAnimation on opacity {
                            running: root.busy
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.35; duration: 520; easing.type: Easing.InOutQuad }
                            NumberAnimation { to: 1.00; duration: 520; easing.type: Easing.InOutQuad }
                            onRunningChanged: if (!running) parent.opacity = 1
                        }
                    }

                    TextInput {
                        id: input
                        Layout.fillWidth: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize + 3
                        selectionColor: Theme.alpha(Theme.accent, 0.45)
                        selectedTextColor: Theme.fg
                        clip: true
                        focus: root.open
                        enabled: !root.awaitingConfirm

                        onAccepted: {
                            root.ask(text);
                            text = "";
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: input.text.length === 0 && !root.awaitingConfirm
                            text: "pergunte alguma coisa…"
                            color: Theme.fgFaint
                            font: input.font
                        }

                        Keys.onEscapePressed: root.hide()
                    }
                }

                // ── o que ele esta fazendo ───────────────────────────────
                Text {
                    Layout.fillWidth: true
                    visible: root.activity.length > 0
                    text: root.activity
                    color: Theme.fgFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 1
                    font.italic: true
                }

                // ── confirmacao ──────────────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    visible: root.awaitingConfirm
                    implicitHeight: confirmCol.implicitHeight + 22
                    radius: Theme.radiusSm
                    color: Theme.alpha(Theme.warning, 0.12)
                    border.width: 1
                    border.color: Theme.alpha(Theme.warning, 0.55)

                    ColumnLayout {
                        id: confirmCol
                        anchors.fill: parent
                        anchors.margins: 11
                        spacing: 7

                        Text {
                            text: "isto vai alterar arquivos:"
                            color: Theme.warning
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 2
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.confirmPreview
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            wrapMode: Text.WrapAnywhere
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            PanelButton {
                                Layout.fillWidth: true
                                text: "aprovar  (Enter)"
                                icon: "󰄬"
                                onActivated: root.respond(true)
                            }

                            PanelButton {
                                Layout.fillWidth: true
                                text: "cancelar  (Esc)"
                                icon: "󰅖"
                                onActivated: root.respond(false)
                            }
                        }
                    }
                }

                // ── resposta ─────────────────────────────────────────────
                Text {
                    Layout.fillWidth: true
                    visible: root.answer.length > 0
                    text: root.answer
                    color: Theme.fgDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize + 1
                    wrapMode: Text.WordWrap
                    lineHeight: 1.35
                }
            }

            // Enter/Esc respondem a confirmacao mesmo sem foco no campo.
            Keys.onReturnPressed: if (root.awaitingConfirm) root.respond(true)
            Keys.onEnterPressed:  if (root.awaitingConfirm) root.respond(true)
            Keys.onEscapePressed: {
                if (root.awaitingConfirm) root.respond(false);
                else root.hide();
            }
            focus: root.awaitingConfirm
        }
    }
}

// Menu de aplicativos — clicável, não só busca.
//
// O launcher de texto (fuzzel) pressupõe que você já sabe o nome do que
// quer. Este menu mostra os aplicativos como grade de ícones: dá para
// navegar com o mouse sem conhecer nenhum comando, que era o buraco real.
//
// Digitar filtra. As setas e o Enter também funcionam, para quem preferir.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    property bool open: false
    property string query: ""

    function toggle() { root.open = !root.open; root.query = ""; }
    function hide() { root.open = false; root.query = ""; }

    IpcHandler {
        target: "apps"
        function toggle(): void { root.toggle(); }
        function show(): void { root.open = true; }
    }

    // Categorias na ordem em que fazem sentido para este usuário: o que ele
    // usa todo dia primeiro, sistema por último.
    readonly property var groups: [
        { label: "Frequentes",  cats: [] },
        { label: "Navegador",   cats: ["WebBrowser", "Network"] },
        { label: "Trabalho",    cats: ["Development", "Office", "Science", "Education"] },
        { label: "Mídia",       cats: ["AudioVideo", "Audio", "Video", "Graphics"] },
        { label: "Sistema",     cats: ["System", "Settings", "Utility"] },
    ]

    // Ficam no topo por serem o que ele de fato abre. Editável à vontade.
    readonly property var favorites: [
        "zen", "firefox", "com.mitchellh.ghostty", "org.kde.dolphin",
        "code", "org.kde.okular", "easyeffects", "org.kde.kate",
    ]

    readonly property var allApps: {
        const out = [];
        if (!DesktopEntries.applications) return out;
        for (const app of DesktopEntries.applications.values) {
            if (app.noDisplay) continue;
            out.push(app);
        }
        out.sort((a, b) => a.name.localeCompare(b.name));
        return out;
    }

    function matches(app, q) {
        if (q.length === 0) return true;
        const needle = q.toLowerCase();
        return (app.name || "").toLowerCase().includes(needle)
            || (app.genericName || "").toLowerCase().includes(needle)
            || (app.comment || "").toLowerCase().includes(needle)
            || (app.keywords || "").toLowerCase().includes(needle);
    }

    readonly property var visible: {
        const q = root.query;
        if (q.length > 0) return root.allApps.filter(a => root.matches(a, q));

        // Sem busca: favoritos primeiro, depois o resto.
        const favs = [], rest = [];
        for (const app of root.allApps) {
            (root.favorites.indexOf(app.id.replace(/\.desktop$/, "")) >= 0 ? favs : rest).push(app);
        }
        favs.sort((a, b) =>
            root.favorites.indexOf(a.id.replace(/\.desktop$/, "")) -
            root.favorites.indexOf(b.id.replace(/\.desktop$/, "")));
        return favs.concat(rest);
    }

    PanelWindow {
        visible: root.open
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "quickshell-apps"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.bgAlt, 0.62)
            MouseArea { anchors.fill: parent; onClicked: root.hide() }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.11
            width: Math.min(920, parent.width - 90)
            height: Math.min(620, parent.height * 0.74)
            radius: Theme.radius + 6
            color: Theme.glass(Theme.surface, 1.13)
            border.width: 1
            border.color: Theme.alpha(Theme.borderFocus, 0.45)

            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                // ── busca ────────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 11

                    Text {
                        text: "󰍉"
                        color: Theme.fgFaint
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize + 5
                    }

                    TextInput {
                        id: search
                        Layout.fillWidth: true
                        focus: root.open
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize + 4
                        selectionColor: Theme.alpha(Theme.accent, 0.4)
                        selectedTextColor: Theme.fg
                        onTextChanged: root.query = text

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text.length === 0
                            text: "digite para filtrar, ou clique num ícone"
                            color: Theme.fgFaint
                            font: search.font
                        }

                        Keys.onEscapePressed: root.hide()
                        Keys.onReturnPressed: {
                            if (root.visible.length > 0) {
                                root.visible[0].execute();
                                root.hide();
                            }
                        }
                    }

                    Text {
                        text: root.visible.length + (root.visible.length === 1 ? " app" : " apps")
                        color: Theme.fgFaint
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.alpha(Theme.border, 0.55)
                }

                // ── grade ────────────────────────────────────────────────
                GridView {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: 108
                    cellHeight: 104
                    model: root.visible
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: cell
                        required property var modelData
                        width: grid.cellWidth
                        height: grid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: Theme.radiusSm
                            color: cellMouse.containsMouse
                                   ? Theme.alpha(Theme.accent, 0.16) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }

                            scale: cellMouse.pressed ? 0.94 : 1.0
                            Behavior on scale { NumberAnimation { duration: 110 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: parent.width - 12
                                spacing: 7

                                Image {
                                    Layout.alignment: Qt.AlignHCenter
                                    // Quickshell.iconPath resolve o nome do
                                    // icone contra o tema ativo (Papirus) e
                                    // devolve caminho de arquivo; o provider
                                    // image://icon nao existe nesta versao.
                                    source: cell.modelData.icon
                                            ? Quickshell.iconPath(cell.modelData.icon, true)
                                            : ""
                                    sourceSize.width: 44
                                    sourceSize.height: 44
                                    width: 44
                                    height: 44
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true

                                    // Sem ícone no tema: cai numa inicial, para a
                                    // grade nunca ter buraco.
                                    Rectangle {
                                        anchors.fill: parent
                                        visible: parent.status !== Image.Ready
                                        radius: 9
                                        color: Theme.alpha(Theme.overlay, 0.7)
                                        Text {
                                            anchors.centerIn: parent
                                            text: (cell.modelData.name || "?").charAt(0).toUpperCase()
                                            color: Theme.fgDim
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 20
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: cell.modelData.name || ""
                                    color: cellMouse.containsMouse ? Theme.fg : Theme.fgDim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 3
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.WordWrap
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                }
                            }

                            MouseArea {
                                id: cellMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { cell.modelData.execute(); root.hide(); }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "clique para abrir · Enter abre o primeiro · Esc fecha"
                    color: Theme.fgFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }
}

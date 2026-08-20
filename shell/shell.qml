// Ponto de entrada do shell.
//
// Uma peca so' governa barra, notificacoes e (na Fase 5) o wallpaper com
// shader. Todas compartilham o mesmo singleton Theme, entao trocar de tema
// move o ambiente inteiro junto, com a mesma curva e a mesma duracao.

import Quickshell
import QtQuick

ShellRoot {
    // Uma barra por monitor. Hoje e' um so' (HDMI-A-1), mas Variants faz a
    // coisa certa se voce plugar outro. O delegate recebe cada item do model
    // como `modelData` — daqui vem o `required property var modelData` do Bar.
    // O wallpaper vem primeiro: fica na layer de fundo, atras de tudo.
    Variants {
        model: Quickshell.screens
        Wallpaper {}
    }

    Variants {
        model: Quickshell.screens
        Bar {}
    }

    Notifications {}

    JarvisOverlay {}

    HelpOverlay {}

    PowerMenu {}

    AppMenu {}

    SettingsPanel {}

    ThemeTransition { id: themeWave }
}

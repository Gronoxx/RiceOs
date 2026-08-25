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

    // Devolve ao workspace de origem a janela recolhida que ganhar foco.
    Minimize {}

    // Alt+Tab com painel: mostra o que esta aberto, o que voce pegaria se
    // soltasse agora, e em que ordem. Registra atalhos globais; quem os aciona
    // e' o hyprland.lua com hl.dsp.global.
    Switcher {}

    PowerMenu {}

    SettingsPanel {}

    ThemeTransition { id: themeWave }
}

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Fonte de verdade do tema dentro do shell.
//
// Le ~/.config/rice/theme.json (gerado por `rice`) e observa o arquivo. Quando
// voce roda `rice set <tema>`, o arquivo muda, este singleton recarrega e TODA
// a interface interpola para as cores novas — os Behaviors abaixo sao o que
// transforma a troca num fade de 800ms em vez de um corte seco.
//
// Nenhum outro arquivo do shell deve conter uma cor literal.

Singleton {
    id: root

    readonly property string configPath: Quickshell.env("HOME") + "/.config/rice/theme.json"

    // ── identidade ───────────────────────────────────────────────────────
    property string themeName:  "nocturne"
    property string themeLabel: "Nocturne"
    property string themeMode:  "dark"

    // ── paleta ───────────────────────────────────────────────────────────
    property color bg:          "#1A1B26"
    property color bgAlt:       "#16161E"
    property color surface:     "#24283B"
    property color surfaceAlt:  "#2F3549"
    property color overlay:     "#414868"
    property color fg:          "#C0CAF5"
    property color fgDim:       "#9AA5CE"
    property color fgFaint:     "#565F89"
    property color accent:      "#7AA2F7"
    property color accent2:     "#BB9AF7"
    property color accent3:     "#9ECE6A"
    property color success:     "#9ECE6A"
    property color warning:     "#E0AF68"
    property color error:       "#F7768E"
    property color info:        "#7DCFFF"
    property color border:      "#3B4261"
    property color borderFocus: "#7AA2F7"

    // ── vidro ────────────────────────────────────────────────────────────
    property real glassOpacity: 0.86
    property int  blurSize:     28

    // ── shader do wallpaper (Fase 5) ─────────────────────────────────────
    property string shaderName:  "aurora"
    property real shaderSpeed:   0.25
    property real shaderReact:   0.5
    property real shaderWarp:    0.3
    property var  shaderColors:  []
    property string artFile:     ""

    // ── metrica compartilhada ────────────────────────────────────────────
    // Centralizado para a barra, os popups e as notificacoes concordarem
    // sobre raio, espacamento e fonte sem repetir numeros soltos.
    readonly property int    barHeight:  40
    readonly property int    radius:     12
    readonly property int    radiusSm:   8
    readonly property int    gap:        9
    readonly property int    padding:    10
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int    fontSize:   12
    readonly property int    transition: 800

    // ── transicao ────────────────────────────────────────────────────────
    Behavior on bg          { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on bgAlt       { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on surface     { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on surfaceAlt  { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on overlay     { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on fg          { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on fgDim       { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on fgFaint     { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on accent      { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on accent2     { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on accent3     { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on success     { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on warning     { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on error       { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on info        { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on border      { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on borderFocus { ColorAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }
    Behavior on glassOpacity { NumberAnimation { duration: root.transition; easing.type: Easing.InOutQuad } }

    // ── helpers ──────────────────────────────────────────────────────────
    // Vidro: a superficie com a opacidade do tema. Usado por barra, popups
    // e notificacoes para que todos tenham exatamente a mesma materialidade.
    function glass(c, extra) {
        return Qt.rgba(c.r, c.g, c.b, root.glassOpacity * (extra === undefined ? 1 : extra));
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // ── carga ────────────────────────────────────────────────────────────
    FileView {
        path: root.configPath
        watchChanges: true
        printErrors: false

        onFileChanged: reload()
        onLoaded: root.applyJson(text())
    }

    function applyJson(raw) {
        let d;
        try {
            d = JSON.parse(raw);
        } catch (e) {
            console.warn("Theme: theme.json invalido —", e);
            return;
        }

        if (d.meta) {
            root.themeName  = d.meta.name  || root.themeName;
            root.themeLabel = d.meta.label || root.themeLabel;
            root.themeMode  = d.meta.mode  || root.themeMode;
        }

        const p = d.palette;
        if (p) {
            root.bg          = p.bg;
            root.bgAlt       = p.bgAlt;
            root.surface     = p.surface;
            root.surfaceAlt  = p.surfaceAlt;
            root.overlay     = p.overlay;
            root.fg          = p.fg;
            root.fgDim       = p.fgDim;
            root.fgFaint     = p.fgFaint;
            root.accent      = p.accent;
            root.accent2     = p.accent2;
            root.accent3     = p.accent3;
            root.success     = p.success;
            root.warning     = p.warning;
            root.error       = p.error;
            root.info        = p.info;
            root.border      = p.border;
            root.borderFocus = p.borderFocus;
        }

        if (d.glass) {
            root.glassOpacity = d.glass.opacity;
            root.blurSize     = d.glass.blur;
        }

        if (d.shader) {
            root.shaderName   = d.shader.name;
            root.shaderSpeed  = d.shader.speed;
            root.shaderReact  = d.shader.audioReact;
            root.shaderWarp   = d.shader.warp;
            root.shaderColors = d.shader.colors || [];
        }

        root.artFile = (d.art && d.art.file) || "";
    }
}

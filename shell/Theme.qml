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
    // Estes valores sao o SOCORRO: valem so' enquanto o theme.json nao foi
    // lido (primeiro quadro do shell, ou o arquivo faltando). Um segundo
    // depois eles ja foram substituidos pelo tema de verdade.
    //
    // Era o `nocturne`, que foi removido. Agora e' o `ember`, e por dois
    // motivos: e' o mais barato dos seis em GPU, e a paleta e' quente e
    // neutra — se o shell subir com ela por engano, ninguem estranha.
    property string themeName:  "ember"
    property string themeLabel: "Ember"
    property string themeMode:  "dark"

    // ── paleta ───────────────────────────────────────────────────────────
    property color bg:          "#1D2021"
    property color bgAlt:       "#161819"
    property color surface:     "#282828"
    property color surfaceAlt:  "#32302F"
    property color overlay:     "#504945"
    property color fg:          "#EBDBB2"
    property color fgDim:       "#BDAE93"
    property color fgFaint:     "#7C6F64"
    property color accent:      "#FE8019"
    property color accent2:     "#8EC07C"
    property color accent3:     "#D3869B"
    property color success:     "#B8BB26"
    property color warning:     "#FABD2F"
    property color error:       "#FB4934"
    property color info:        "#83A598"
    property color border:      "#3C3836"
    property color borderFocus: "#FE8019"

    // Cores-alvo, deliberadamente SEM Behavior.
    //
    // As de cima levam 800ms interpolando até o novo tema — é isso que faz o
    // ambiente trocar de cor junto, com a mesma curva. Mas quem precisa da cor
    // NOVA no instante do anúncio, e não daqui a 800ms, não pode ler dali: no
    // meio da interpolação `accent` ainda devolve quase a cor antiga. A onda de
    // transição é esse caso — ela anuncia o tema que está chegando, e leria a
    // cor de quem está saindo.
    property color accentTarget:  "#FE8019"
    property color accent2Target: "#8EC07C"

    // ── vidro ────────────────────────────────────────────────────────────
    property real glassOpacity: 0.86
    property int  blurSize:     28

    // ── shader do wallpaper (Fase 5) ─────────────────────────────────────
    property string shaderName:  "ember"
    property real shaderSpeed:   0.25
    property real shaderReact:   0.5
    property real shaderWarp:    0.3
    property var  shaderColors:  []
    property string artFile:     ""

    // ── metrica compartilhada ────────────────────────────────────────────
    // Centralizado para a barra, os popups e as notificacoes concordarem
    // sobre raio, espacamento e fonte sem repetir numeros soltos.
    readonly property int    barHeight:  42
    readonly property int    radius:     12
    readonly property int    radiusSm:   8
    readonly property int    gap:        10
    readonly property int    padding:    10

    // Duas familias, com papeis distintos.
    //
    // `fontUI` (Inter) e' para texto que se le': rotulos, menus, notificacoes.
    // Uma sans desenhada para interface tem altura-x maior e espacamento mais
    // solto que uma monoespacada, e e' o que separa uma barra "limpa" de uma
    // barra "de terminal".
    //
    // `fontMono` fica so' para NUMERO QUE MUDA — relogio, porcentagem de CPU,
    // volume. Em monoespacada os digitos tem largura fixa, entao o campo nao
    // treme a cada atualizacao. Usar mono no resto e' o que dava ao ambiente o
    // ar de ferramenta de dev.
    readonly property string fontUI:     "Inter"
    readonly property string fontMono:   "JetBrainsMono Nerd Font"
    // Mantido: os modulos existentes referenciam este nome para os glifos Nerd.
    readonly property string fontFamily: root.fontMono
    readonly property int    fontSize:   13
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
            root.accentTarget  = p.accent;
            root.accent2Target = p.accent2;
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

        // Por último de propósito: `themeName` é o gatilho da onda de
        // transição, e ela lê accentTarget. Anunciar a troca antes de a paleta
        // estar aplicada faria a onda sair na cor do tema que está saindo.
        if (d.meta) {
            root.themeName  = d.meta.name  || root.themeName;
            root.themeLabel = d.meta.label || root.themeLabel;
            root.themeMode  = d.meta.mode  || root.themeMode;
        }
    }
}

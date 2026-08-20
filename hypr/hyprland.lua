-- Hyprland 0.56 — configuracao em Lua (formato oficial desta versao).
-- Estavel e versionada. As CORES vem de colors.lua, gerado por `rice`;
-- este arquivo nunca muda quando voce troca de tema.

local home = os.getenv("HOME")
local C = dofile(home .. "/.config/hypr/colors.lua")

-- ═══════════════════════════════════════════════════════ monitor
-- HDMI-A-1 @ 120Hz. As animacoes abaixo foram calibradas para 120Hz;
-- em 60Hz pareceriam lentas.
hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@119.99", position = "0x0", scale = 1 })
hl.monitor({ output = "",         mode = "preferred",        position = "auto",  scale = "auto" })

-- ═══════════════════════════════════════════════════════ ambiente
-- NVIDIA: o driver 610 tem explicit sync, entao nao o desligamos aqui.
-- Se a tela congelar, veja a nota no fim do arquivo.
hl.env("LIBVA_DRIVER_NAME",          "nvidia")
hl.env("__GLX_VENDOR_LIBRARY_NAME",  "nvidia")
hl.env("NVD_BACKEND",                "direct")

hl.env("QT_QPA_PLATFORM",                      "wayland;xcb")
-- Apps Qt seguem o tema pelo plasma-integration, que le o kdeglobals — e o
-- kdeglobals ja e' gerado pelo nosso motor (templates/kde-colors.tmpl).
--
-- Por que NAO qt6ct: apps KDE (Dolphin, Okular, Kate, Ark, Gwenview) sao a
-- maioria do que ele usa, e com qt6ct eles saem com tema CLARO no meio de um
-- ambiente escuro. Verificado numa sessao aninhada.
hl.env("QT_QPA_PLATFORMTHEME",                 "kde")
-- Deixamos os apps Qt desenharem a propria barra de titulo: com janelas
-- flutuantes, e' de onde vem o botao de fechar que se acha com o mouse.
-- hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION",  "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR",          "1")
hl.env("GDK_BACKEND",                          "wayland,x11")
hl.env("MOZ_ENABLE_WAYLAND",                   "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT",         "auto")
hl.env("SDL_VIDEODRIVER",                      "wayland")
hl.env("XCURSOR_THEME",                        "WhiteSur-cursors")
hl.env("XCURSOR_SIZE",                         "24")
hl.env("HYPRCURSOR_THEME",                     "WhiteSur-cursors")
hl.env("HYPRCURSOR_SIZE",                      "24")

-- ═══════════════════════════════════════════════════════ programas
local terminal = "ghostty"
local files    = "dolphin"
local launcher = "fuzzel"

-- ═══════════════════════════════════════════════════════ look and feel
hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 12,
        border_size = 2,

        col = {
            -- Gradiente em 45 graus: da' direcao a luz e evita a moldura
            -- chapada que todo rice tem.
            active_border   = { colors = { C.accent, C.accent2 }, angle = 45 },
            inactive_border = C.border,
        },

        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 12,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,

        shadow = {
            enabled      = true,
            range        = 26,
            render_power = 3,
            color        = C.shadow,
        },

        blur = {
            enabled  = true,
            size     = 8,
            passes   = 3,
            -- Ruido e contraste sao o que separam "vidro" de "borrao":
            -- sem eles o blur parece um filtro barato.
            noise      = 0.015,
            contrast   = 1.10,
            brightness = 0.92,
            vibrancy   = 0.20,
            vibrancy_darkness = 0.10,
            popups            = true,
            popups_ignorealpha = 0.4,
            new_optimizations  = true,
            ignore_opacity     = true,
        },
    },

    animations = { enabled = true },

    dwindle = {
        preserve_split      = true,
        smart_resizing      = true,
        default_split_ratio = 1.20,
    },

    master = { new_status = "master", mfact = 0.55 },

    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        force_default_wallpaper  = 0,
        focus_on_activate        = true,
        animate_manual_resizes   = false,  -- arrastar fica mais preciso sem animacao
        vrr                      = 0,      -- este monitor nao tem VRR
    },

    input = {
        -- GMK67 (layout ANSI). Ele se apresenta como teclado Apple
        -- (VID 05ac:024f, fabricante hfd.cn) porque esta no modo Mac —
        -- por isso o kernel carrega hid_apple nele.
        -- us+intl da' acentos por dead key (' + a = a'), igual ao que voce
        -- ja usa no Plasma (~/.config/kxkbrc).
        -- NAO troque para "br": o layout fisico e' ANSI, nao ABNT2.
        kb_layout  = "us",
        kb_variant = "intl",
        kb_model   = "pc105",

        follow_mouse  = 1,
        sensitivity   = 0,
        accel_profile = "flat",

        touchpad = { natural_scroll = true },
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- ═══════════════════════════════════════════════════════ animacoes
-- Curvas autorais. `snap` e `settle` sao beziers; `bounce` e' mola, que da'
-- um assentamento mais organico do que qualquer bezier consegue.
hl.curve("snap",    { type = "bezier", points = { { 0.20, 1.00 }, { 0.20, 1.00 } } })
hl.curve("glide",   { type = "bezier", points = { { 0.16, 1.00 }, { 0.30, 1.00 } } })
hl.curve("settle",  { type = "bezier", points = { { 0.40, 0.00 }, { 0.20, 1.00 } } })
hl.curve("linear",  { type = "bezier", points = { { 0.00, 0.00 }, { 1.00, 1.00 } } })
hl.curve("bounce",  { type = "spring", mass = 1, stiffness = 260, dampening = 22 })

hl.animation({ leaf = "global",        enabled = true, speed = 4.5, bezier = "glide" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.5, spring = "bounce", style = "popin 88%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 3.5, bezier = "snap",   style = "popin 92%" })
hl.animation({ leaf = "border",        enabled = true, speed = 6.0, bezier = "settle" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.5, bezier = "glide" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.0, bezier = "glide" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 3.5, bezier = "glide",  style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 2.0, bezier = "linear", style = "fade" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 5.0, bezier = "glide",  style = "slidefade 15%" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 5.0, bezier = "glide",  style = "slidefade 15%" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 5.0, bezier = "glide",  style = "slidefade 15%" })

-- ═══════════════════════════════════════════════════════ atalhos
local mod = "SUPER"

hl.bind(mod .. " + Return",     hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + Q",          hl.dsp.window.close())
hl.bind(mod .. " + E",          hl.dsp.exec_cmd(files))
hl.bind(mod .. " + R",          hl.dsp.exec_cmd(launcher))
hl.bind(mod .. " + F",          hl.dsp.window.fullscreen())
-- Super+Espaco abre o lancador. E' a tecla que Spotlight, krunner e o menu
-- do Windows usam; insistir na convencao de tiling puro (Super+R) so' serve
-- para quem ja conhece Hyprland. Super+R continua funcionando.
hl.bind(mod .. " + Space",         hl.dsp.exec_cmd("qs ipc call apps toggle"))
hl.bind(mod .. " + SHIFT + Space", hl.dsp.window.float({ action = "toggle" }))

-- Alt+Tab: trocar de janela como em qualquer sistema, sem saber workspace.
hl.bind("ALT + Tab",         hl.dsp.window.cycle_next())
hl.bind("ALT + SHIFT + Tab", hl.dsp.window.cycle_next({ reverse = true }))

-- Super+S organiza TODAS as janelas desta area em grade (entra em tiling).
-- Super+Shift+S devolve todas ao modo solto.
hl.bind(mod .. " + S",         hl.dsp.exec_cmd(home .. "/.rice/bin/rice-tile grid"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(home .. "/.rice/bin/rice-tile float"))
hl.bind(mod .. " + P",          hl.dsp.window.pseudo())
hl.bind(mod .. " + L",          hl.dsp.exec_cmd("hyprlock"))
hl.bind(mod .. " + SHIFT + Q",  hl.dsp.exit())

-- Volta para a sessao do Plasma (que roda em outro terminal virtual) sem
-- encerrar o Hyprland. Existe porque a tecla Fn deste teclado esta quebrada
-- e Ctrl+Alt+F1 depende dela.
hl.bind(mod .. " + Escape", hl.dsp.exec_cmd(home .. "/.rice/bin/rice-switch-session"),
        { description = "voltar para a sessao do Plasma" })

-- Ajuda. Um compositor sem barra de menu nao tem como se explicar sozinho,
-- entao a tela de atalhos aparece na primeira execucao e fica a um toque.
hl.bind(mod .. " + slash", hl.dsp.exec_cmd("qs ipc call help toggle"),
        { description = "mostrar os atalhos" })
hl.bind(mod .. " + H",     hl.dsp.exec_cmd("qs ipc call help toggle"),
        { description = "mostrar os atalhos" })

-- Menu de energia: bloquear, suspender, sair, reiniciar, desligar.
hl.bind(mod .. " + X", hl.dsp.exec_cmd("qs ipc call power toggle"),
        { description = "menu de energia" })

-- Configuracoes: tema clicavel e atalho para as ferramentas do sistema.
hl.bind(mod .. " + comma", hl.dsp.exec_cmd("qs ipc call settings toggle"),
        { description = "configuracoes" })

-- Tese: pendencias num terminal. Super+P de "pendencias" — Super+T ja e'
-- "proximo tema", e trocar quebraria a unica tecla ja exercitada.
hl.bind(mod .. " + P", hl.dsp.exec_cmd("ghostty -e sh -c 'tese pendencias; read'"),
        { description = "pendencias da tese" })

-- ambiente autoral
hl.bind(mod .. " + T",          hl.dsp.exec_cmd(home .. "/.rice/bin/rice next"))
hl.bind(mod .. " + SHIFT + T",  hl.dsp.exec_cmd(home .. "/.rice/bin/rice prev"))

-- Jarvis
-- Super+A abre o overlay de texto (o Quickshell expoe um IpcHandler).
hl.bind(mod .. " + A", hl.dsp.exec_cmd("qs ipc call jarvis toggle"),
        { description = "Jarvis — perguntar por texto" })

-- Super+V e' PUSH-TO-TALK: grava enquanto voce SEGURA e transcreve ao SOLTAR.
-- O microfone nunca fica ligado sozinho — nao ha escuta continua nem palavra
-- de ativacao. Sao dois binds na mesma tecla: um no press, outro no release.
hl.bind(mod .. " + V", hl.dsp.exec_cmd(home .. "/.rice/jarvis/bin/jarvis-voice start"),
        { description = "Jarvis — falar (segure)" })
hl.bind(mod .. " + V", hl.dsp.exec_cmd(home .. "/.rice/jarvis/bin/jarvis-voice stop"),
        { release = true, description = "Jarvis — enviar o que foi falado" })
hl.bind(mod .. " + C",          hl.dsp.exec_cmd(
    "cliphist list | " .. launcher .. " --dmenu | cliphist decode | wl-copy"))

-- foco (vim + setas)
-- H ficou para a ajuda; o foco a esquerda usa a seta ou Super+Y.
for key, dir in pairs({ Y = "left", J = "down", K = "up", L = "right" }) do
    hl.bind(mod .. " + " .. key, hl.dsp.focus({ direction = dir }))
end
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + " .. dir, hl.dsp.focus({ direction = dir }))
end

-- mover janela
for key, dir in pairs({ H = "left", J = "down", K = "up", L = "right" }) do
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
end

-- workspaces
for i = 1, 10 do
    local key = i % 10
    hl.bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mod .. " + TAB",          hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + SHIFT + TAB",  hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + mouse_down",   hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",     hl.dsp.focus({ workspace = "e-1" }))

hl.bind(mod .. " + grave",         hl.dsp.workspace.toggle_special("scratch"))
hl.bind(mod .. " + SHIFT + grave", hl.dsp.window.move({ workspace = "special:scratch" }))

hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- screenshot
hl.bind("Print",         hl.dsp.exec_cmd('grim -g "$(slurp)" - | swappy -f -'))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("grim - | wl-copy"))
hl.bind(mod .. " + Print", hl.dsp.exec_cmd('grim -g "$(slurp)" - | wl-copy'))

-- midia (funciona com o fone Bluetooth via MPRIS)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })

-- ═══════════════════════════════════════════════════════ regras de janela
-- A tela de pedido de doacao do Hyprland aparece sozinha de tempos em tempos
-- e rouba o foco. Ela e' legitima, mas atrapalha o uso: mandamos para um
-- workspace especial em vez de deixar no meio da sessao.
hl.window_rule({
    name  = "hyprland-donate",
    match = { class = "^hyprland-donate-screen$" },
    workspace = "special:silent",
    no_focus = true,
})

-- ═══════════════════════════════════════════════════════ modelo de janela
-- FLUTUANTE POR PADRAO. As janelas abrem soltas, como no Plasma ou no
-- Windows: voce arrasta, redimensiona e sobrepoe com o mouse, sem precisar
-- entender tiling para usar o computador.
--
-- O tiling nao sumiu: Super+S organiza o espaco de trabalho inteiro em grade,
-- e Super+Shift+Espaco solta uma janela especifica. E' o Plasma com os
-- superpoderes disponiveis, nao obrigatorios.
hl.window_rule({
    name  = "float-by-default",
    match = { class = ".*" },
    float = true,
})

-- Tamanho e posicao de partida: 68% da tela, centralizado. Sem isto cada app
-- abre no tamanho que ele acha bom, e alguns abrem minusculos.
hl.window_rule({
    name  = "float-sane-size",
    match = { class = ".*", float = true },
    size  = "68% 72%",
})

hl.window_rule({
    name  = "float-centered",
    match = { class = ".*", float = true },
    center = true,
})

hl.window_rule({
    name  = "suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true,
              fullscreen = false, pin = false },
    no_focus = true,
})

hl.window_rule({
    name  = "float-dialogs",
    match = { class = "^(pavucontrol|blueman-manager|nm-connection-editor|org.kde.polkit-kde-authentication-agent-1)$" },
    float = true,
})

hl.window_rule({
    name  = "float-file-pickers",
    match = { title = "^(Open File|Save File|Save As|Escolher arquivo)(.*)$" },
    float = true,
})

-- Jogos e video: sem blur, sem animacao — a GPU e' toda deles.
hl.window_rule({
    name  = "games-raw",
    match = { class = "^steam_app_.*$" },
    no_blur = true,
    no_anim = true,
    immediate = true,
})

hl.window_rule({
    name  = "video-no-blur",
    match = { class = "^(mpv|vlc|haruna)$" },
    no_blur = true,
    idle_inhibit = "focus",
})

-- Picture-in-picture segue voce entre os workspaces.
hl.window_rule({
    name  = "pip",
    match = { title = "^(Picture-in-Picture|Imagem em imagem)$" },
    float = true,
    pin   = true,
    size  = "480 270",
})

-- O launcher e as notificacoes ganham o mesmo vidro das janelas.
hl.layer_rule({ name = "blur-launcher",  match = { namespace = "^launcher$" },      blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-notif",     match = { namespace = "^notifications$" }, blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-quickshell",match = { namespace = "^quickshell.*$" },  blur = true, ignore_alpha = 0.3 })

-- ═══════════════════════════════════════════════════════ inicializacao
hl.on("hyprland.start", function()
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    hl.exec_cmd("wl-paste --type text  --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("hypridle")
    -- A barra e as notificacoes sao uma peca so'; na Fase 5 o wallpaper com
    -- shader entra no mesmo processo. Nada de mako: o Quickshell ja serve o
    -- org.freedesktop.Notifications.
    -- Sem -p: assim o shell roda como a config "default", que e' onde o
    -- `qs ipc call` dos atalhos procura. Com -p, o processo subia mas TODOS
    -- os atalhos falhavam com "could not find default config" — foi o que
    -- deixou a sessao sem nada respondendo.
    hl.exec_cmd("quickshell")
    -- Um terminal ja aberto: assim a sessao nunca comeca numa tela que
    -- parece nao responder a nada.
    -- Monta pendrive e cartao sozinho, com notificacao.
    hl.exec_cmd("udiskie --no-tray --notify --automount")

    -- Sem isto, o que voce copia some quando fecha a janela de origem:
    -- no Wayland quem guarda a area de transferencia e' o app, nao o sistema.
    hl.exec_cmd("wl-clip-persist --clipboard regular")

    -- Reduz a luz azul depois das 20h.
    hl.exec_cmd("hyprsunset -t 4000")

    -- DOCK (nwg-dock-hyprland, do repo oficial).
    --
    -- Peca da comunidade, nao escrita aqui: mostra aplicativos fixados e as
    -- janelas abertas, com botao de menu. E' o elemento que mais aproxima o
    -- ambiente de um desktop tradicional — um alvo grande, visivel e clicavel.
    --
    -- -d  aparece ao encostar o mouse na base da tela, some depois
    -- -c  o botao de menu abre NOSSO menu de aplicativos, ja tematizado
    hl.exec_cmd(home .. "/.rice/bin/rice-dock")

    hl.exec_cmd("ghostty")
end)

-- ═══════════════════════════════════════════════════════ NVIDIA — escape
-- Se a tela CONGELAR (sintoma conhecido do modulo open em algumas versoes),
-- descomente e reinicie a sessao:
--
-- hl.config({ render = { explicit_sync = 0 } })
--
-- E, se o cursor piscar ou sumir:
-- hl.config({ cursor = { no_hardware_cursors = true } })

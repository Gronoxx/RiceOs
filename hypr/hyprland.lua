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

-- ── MONITOR FANTASMA (WAYLAND-1) ─────────────────────────────────────────────
-- Sintoma: aparece um SEGUNDO ponto de workspace na barra. Clicar nele manda o
-- foco e o cursor para uma tela que nao existe fisicamente — a seta some e o
-- teclado deixa de responder, porque o foco esta num monitor invisivel.
--
-- Causa (medida em 24/08/2026, no log do aquamarine): esta sessao sobe de um
-- TTY com o Plasma AINDA VIVO. O backend Wayland do aquamarine chama
-- wl_display_connect(NULL) e o libwayland, quando WAYLAND_DISPLAY nao esta
-- definido, NAO desiste: ele assume o nome padrao "wayland-0" — que e'
-- exatamente o socket do kwin. A conexao da' certo, o backend Wayland sobe
-- junto com o DRM e cria uma saida extra de 1280x720 em 1920,0.
--
-- Por isso o `unset WAYLAND_DISPLAY` que estava no rice-hypr-tty nunca
-- resolveu: apagar a variavel e' justamente o caso em que o padrao entra em
-- acao. O script agora aponta a variavel para um socket inexistente, que e' o
-- conserto de raiz; esta linha e' a rede de seguranca, e vale mesmo se o
-- Hyprland subir por um caminho que nao seja o script.
--
-- Se um dia voce QUISER rodar o Hyprland aninhado dentro de outra sessao para
-- testar, comente esta linha: e' ela que apagaria a unica tela que voce teria.
hl.monitor({ output = "WAYLAND-1", disabled = true })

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

-- ACENTOS E APOSTROFO EM APPS GTK4 — nao tire esta linha.
--
-- O layout e' us+intl, em que ' e' um ACENTO MORTO: quem monta o caractere
-- final e' o cliente, nao o compositor. Sem IM_MODULE, o GTK4 escolhe o modulo
-- "wayland", que espera um servidor de metodo de entrada (fcitx, ibus) para
-- compor — e nao ha nenhum rodando aqui. O acento morto entao vaza como tecla
-- crua: no Ghostty ele chegava como ESC.
--
-- Medido em 23/08/2026, digitando  t + acento + e  dentro do Ghostty:
--    sem a variavel:            t^[e     (ESC no meio, acento perdido)
--    GTK_IM_MODULE=simple:      té      (correto)
--
-- Por que passou despercebido: apps GTK3 (nwg-drawer) e o Zen ja compunham
-- certo por conta propria. So' o GTK4 quebrava — e o Ghostty e' GTK4.
-- Repetida em bin/rice-hypr-tty, no ambiente do processo Hyprland: hl.env so'
-- alcanca o que o compositor lanca DIRETO, e um app aberto pelo dock herda o
-- ambiente do dock, nao o do compositor.
hl.env("GTK_IM_MODULE",                        "simple")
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

        -- FOCO POR CLIQUE, nao por passagem do mouse.
        --
        -- 1 (o padrao) e' "focus follows mouse": passar a seta por cima de uma
        -- janela ja' rouba o teclado dela. Aqui, onde tudo abre flutuante e
        -- centralizado, as janelas se cobrem — e o efeito medido foi este:
        -- voce clica no Ghostty, ele recebe o foco mas NAO vem para frente,
        -- voce move a seta para digitar, ela cruza a janela que ficou por cima
        -- e o teclado vai junto. Da' a sensacao de perder o controle da janela.
        --
        -- 2 = detached: a seta continua entregando rolagem e hover para a
        -- janela sob ela (da' para rolar uma janela de fundo sem foca-la, como
        -- no macOS), mas o TECLADO so' troca de dono no clique. E' o que o
        -- Plasma e o Windows fazem, e o que a mao ja espera.
        follow_mouse  = 2,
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

-- ═══════════════════════════════════════════════════════ barras de titulo
-- O Hyprland aceita o pedido de decoracao do lado do SERVIDOR e desenha... so'
-- a borda. Nenhuma barra, nenhum botao de fechar. Nao ha opcao para desligar
-- isso: as 353 chaves de `hyprctl descriptions` foram varridas. O resultado e'
-- que Ghostty, Dolphin, Okular e Kate abrem sem lugar nenhum para clicar e
-- fechar — e num ambiente onde tudo abre flutuante, isso e' grave.
--
-- O hyprbars (hyprwm/hyprland-plugins, o mesmo autor do compositor) resolve
-- desenhando a barra pelo compositor. Fica igual em todo app, e as cores vem
-- da paleta: trocar de tema troca as barras junto.
--
-- SEGURANCA DE VERSAO: o pacote e' `hyprland-plugin-hyprbars`, que depende de
-- `hyprland>=0.56.0 hyprland<0.57.0`. O pacman impede a dessincronizacao — um
-- upgrade do compositor fica bloqueado ate o plugin acompanhar. Se ainda assim
-- a .so faltar, este bloco falha e a sessao sobe sem barras; nao derruba nada.
hl.plugin.load("/usr/lib/libhyprbars.so")

hl.config({
    plugin = {
        hyprbars = {
            bar_height     = 34,
            bar_color      = C.surface,
            ["col.text"]   = C.fg_dim,
            bar_text_size  = 11,
            bar_text_font  = "JetBrainsMono Nerd Font",
            bar_text_align = "center",
            bar_padding        = 12,
            bar_button_padding = 9,
            -- Sem estes dois a barra briga com decoration:rounding e a janela
            -- sai quadrada em cima e redonda embaixo.
            bar_part_of_window         = true,
            bar_precedence_over_border = true,
            bar_buttons_alignment      = "left",
            -- O simbolo so' aparece com o ponteiro em cima. Em repouso sao tres
            -- circulos limpos — a leitura e' a cor, nao o glifo.
            icon_on_hover = true,
            -- Janela sem foco: circulos apagados, como no macOS.
            inactive_button_color = C.overlay,
        },
    },
})

-- Tres botoes redondos a esquerda, na ordem do macOS. As cores sao os PAPEIS
-- semanticos da paleta, nao vermelho/amarelo/verde literais: assim acompanham
-- o tema em vez de destoar dele.
--
-- A assinatura e' uma TABELA { bg_color, fg_color, size, icon, action } — foi
-- lida do proprio binario, que rejeita qualquer outra forma em silencio: com
-- argumentos posicionais a chamada "funciona" e nenhum botao aparece.
--
-- Os simbolos sao × − + em vez de glifos de Nerd Font: ja houve um caso neste
-- projeto em que o glifo escolhido virou outro desenho na fonte instalada.
-- Estes tres existem em qualquer fonte.
--
-- O Hyprland nao tem "minimizar". O workspace especial e' o equivalente
-- honesto: a janela sai da tela e volta pelo dock, que mostra as abertas.
--
-- Recolher e' script, e nao uma linha, porque mover para o especial NAO basta:
-- ao ganhar uma janela o workspace especial se ABRE sozinho, sobreposto ao
-- atual, e a janela continua na tela. O `rice-minimize` confere o estado e
-- esconde. O porque completo esta escrito la' dentro.
local function botao(cor, simbolo, acao)
    hl.plugin.hyprbars.add_button({
        bg_color = cor,
        fg_color = C.bg_alt,
        size     = 12,
        icon     = simbolo,
        action   = acao,
    })
end

-- ATENCAO AO FORMATO DA ACAO. Com config em Lua, o `hyprctl dispatch` NAO
-- aceita mais a forma classica: `hyprctl dispatch killactive` responde
-- "expected a dispatcher", e qualquer coisa com espaco ou dois-pontos
-- (`fullscreen 1`, `movetoworkspacesilent special:x`) morre no parser de Lua
-- antes de chegar ao compositor. O argumento tem que ser uma EXPRESSAO Lua.
--
-- Isso nao da erro visivel: o botao simplesmente nao faz nada quando clicado.
-- As tres formas abaixo foram executadas a mao e conferidas pelo efeito.
botao(C.error,   "×", [[hyprctl dispatch 'hl.dsp.window.close()']])
botao(C.warning, "−", home .. "/.rice/bin/rice-minimize")
-- O botao verde NAO usa o modo tela cheia do compositor. Ver o cabecalho do
-- rice-maximize: com uma janela em tela cheia, o Hyprland desenha as
-- flutuantes por cima mas entrega o INPUT para a de baixo — a janela fica na
-- sua frente e nao aceita clique, arrasto nem teclado. Medido em 24/08/2026.
-- Aqui "maximizar" mantem a janela solta e a estica ate' a area util.
botao(C.success, "+", home .. "/.rice/bin/rice-maximize")

-- A janela recolhida NAO se perde: ela continua no dock, com o ponto de
-- "aberta" embaixo do icone, e um clique a traz de volta. Conferido — o
-- nwg-dock lista janelas de workspace especial como qualquer outra.

-- BARRA DUPLA: se algum dia um app aparecer com DUAS barras — a do hyprbars e
-- a que ele mesmo desenha — a saida e' uma window_rule desligando o plugin
-- para aquela classe. A chave e' `plugin:hyprbars:enabled`.
--
-- Conferido em 23/08/2026 com Zen, EasyEffects, Ghostty, Dolphin e Okular:
-- NENHUM precisa disso. Todos pedem decoracao ao servidor e abrem mao da
-- propria barra, entao o hyprbars nao concorre com nada. O aviso fica porque
-- um app futuro pode se comportar diferente — e porque a regra so' vale se
-- existir ANTES da janela abrir; aplicada depois, nao acontece nada.

-- ═══════════════════════════════════════════════════════ atalhos
local mod = "SUPER"

hl.bind(mod .. " + Return",     hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + Q",          hl.dsp.window.close())
hl.bind(mod .. " + E",          hl.dsp.exec_cmd(files))
hl.bind(mod .. " + R",          hl.dsp.exec_cmd(launcher))
hl.bind(mod .. " + F",          hl.dsp.window.fullscreen())
-- Super+Espaco abre a GRADE de aplicativos (nwg-drawer): tela cheia, com
-- icones, categorias e busca. E' a tecla que Spotlight, krunner e o menu do
-- Windows usam.
--
-- Super+R continua abrindo o fuzzel, que e' outra coisa: uma linha de texto
-- para quem JA sabe o nome do que quer. Um nao substitui o outro.
hl.bind(mod .. " + Space",         hl.dsp.exec_cmd("nwg-drawer"))
hl.bind(mod .. " + SHIFT + Space", hl.dsp.window.float({ action = "toggle" }))

-- ═══════════════════════════════════════════════════════ Alt+Tab com painel
-- O `cyclenext` do Hyprland troca o foco e mais nada: voce aperta as cegas e
-- descobre onde parou depois. O shell/Switcher.qml desenha o painel que o
-- Windows e o macOS desenham — o que esta aberto, o que voce pega se soltar
-- agora, e em que ordem. A ordem e' a de USO RECENTE (`focusHistoryID`), entao
-- um Alt+Tab sozinho alterna entre as duas ultimas janelas, como a mao espera.
--
-- ── POR QUE hl.dsp.global E NAO exec_cmd ─────────────────────────────────────
-- `hl.dsp.global` fala com o shell pelo protocolo hyprland-global-shortcuts: a
-- tecla vai do compositor DIRETO para o processo do Quickshell, sem subir
-- processo nenhum. Um `qs ipc call` a cada toque no Tab pagaria a partida de um
-- binario por tecla — atraso visivel justamente no atalho que precisa ser
-- instantaneo.
--
-- A string e' `appid:nome`, e os quatro nomes sao registrados pelo Switcher.
-- Se um dia parar de responder, confira com `hyprctl globalshortcuts`.
--
-- ── A CONFIRMACAO E' A SOLTURA DO ALT ────────────────────────────────────────
-- `release = true` na propria tecla Alt_L: segura Alt, bate Tab quantas vezes
-- quiser, solta para escolher. `non_consuming` para que a soltura continue
-- chegando aos aplicativos — senao algum deles ficaria achando que o Alt
-- continua pressionado.
--
-- DEPENDE DO SHELL: com o Quickshell parado o Alt+Tab nao faz nada, porque o
-- despachante global cai no vazio. O Super+setas continua funcionando.
hl.bind("ALT + Tab",         hl.dsp.global("quickshell:switchNext"))
hl.bind("ALT + SHIFT + Tab", hl.dsp.global("quickshell:switchPrev"))
hl.bind("ALT + Escape",      hl.dsp.global("quickshell:switchCancel"))
-- Nao ha bind para confirmar: quem confirma e' o proprio Switcher, um pouco
-- depois de voce SOLTAR O TAB. A tentativa de usar a soltura do Alt foi medida
-- e descartada — o porque esta escrito no shell/Switcher.qml, junto dos
-- numeros.

-- Organiza TODAS as janelas desta area em grade (entra em tiling), ou devolve
-- todas ao modo solto. O par mora na letra G, de "grade": Super+Shift+S saiu
-- daqui para ser o print, que e' a tecla que o Windows e o Spectacle usam e
-- que a mao ja conhece. Super+S fica como apelido de Super+G, para nao quebrar
-- o que ja estava decorado.
hl.bind(mod .. " + G",         hl.dsp.exec_cmd(home .. "/.rice/bin/rice-tile grid"))
hl.bind(mod .. " + SHIFT + G", hl.dsp.exec_cmd(home .. "/.rice/bin/rice-tile float"))
hl.bind(mod .. " + S",         hl.dsp.exec_cmd(home .. "/.rice/bin/rice-tile grid"))

-- Print: recorta um pedaco e abre o editor de anotacao. Nao existe caminho
-- pelo Spectacle aqui — as duas sessoes dividem o mesmo D-Bus de usuario, o
-- pedido cai na instancia que ja vive no Plasma e a janela abre LA'. Este e' o
-- caminho nativo, e o unico que funciona nesta sessao.
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd('grim -g "$(slurp)" - | swappy -f -'),
        { description = "recortar um pedaco da tela" })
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

-- Torneio de IAs: escolher a decisao, o juri, e depois colar e recolher.
-- Super+D de "deliberacao". T, P e C ja estao tomados (tema, pendencias,
-- clipboard) e nenhuma tecla de funcao entra em atalho nenhum deste ambiente,
-- porque a tecla Fn deste teclado esta quebrada.
hl.bind(mod .. " + D", hl.dsp.exec_cmd("qs ipc call torneio abrir"),
        { description = "torneio de IAs" })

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
-- Salva em arquivo e poe o CAMINHO no clipboard: e' assim que se aponta
-- uma tela para o Claude Code, que le imagem por caminho, nao por bitmap.
hl.bind(mod .. " + SHIFT + Print", hl.dsp.exec_cmd("rice-print"))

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

-- ═══════════════════════════════════════════════════════ foco e empilhamento
-- No Hyprland, dar foco a uma janela NAO a traz para frente. Num ambiente de
-- tiling isso nunca aparece, porque as janelas nao se cobrem; aqui, onde tudo
-- abre flutuante e centralizado no mesmo lugar, aparece o tempo todo.
--
-- MEDIDO em 24/08/2026, com duas janelas sobrepostas e captura de tela: depois
-- de `hl.dsp.focus` na janela de tras, os semaforos dela acendem — ela tem o
-- teclado — e a janela da frente CONTINUA desenhada por cima. Voce digita as
-- cegas, numa janela que nao esta vendo.
--
-- Era isto que quebrava, ao mesmo tempo, o Alt+Tab, o clique no dock, o clique
-- na barra de janelas e o clique na propria janela: todos apenas mudavam o
-- foco, e nenhum deles mexia na ordem de empilhamento.
--
-- Nao existe opcao de configuracao para "elevar ao focar": as 353 chaves de
-- `hyprctl descriptions` foram varridas. O conserto e' este gancho — sempre
-- que o foco muda de janela, a nova dona do teclado vem para frente. Um lugar
-- so', valendo para TODO caminho de foco, inclusive os que ainda nao existem.
--
-- So' e' confortavel junto com `follow_mouse = 2`: com o padrao 1, passar a
-- seta por cima ja' mudaria o foco, e as janelas se reempilhariam sozinhas a
-- cada movimento do mouse.
hl.on("window.active", function()
    hl.dispatch(hl.dsp.window.bring_to_top())
end)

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

-- O dock e o lancador sao GTK, nao Quickshell — precisam da propria regra. Sem
-- ela o `background: rgba(...)` do CSS deles vira transparencia crua: da' para
-- ler o que esta atras. O vidro que o templates/dock.tmpl descreve so' existe
-- a partir daqui.
hl.layer_rule({ name = "blur-dock",   match = { namespace = "^nwg-dock$" },   blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-drawer", match = { namespace = "^nwg-drawer$" }, blur = true, ignore_alpha = 0.3 })

-- ═══════════════════════════════════════════════════════ inicializacao
--
-- ── POR QUE NAO EXISTE graphical-session.target AQUI ─────────────────────────
-- A receita comum de Hyprland manda criar um `hyprland-session.target` com
-- BindsTo=graphical-session.target e liga-lo na subida. Aqui isso foi
-- deliberadamente NAO feito, por duas razoes medidas em 24/08/2026:
--
--  1. Nao serve para nada nesta maquina. O unico servico proprio, o
--     jarvis.service, e' WantedBy=default.target e so' usa graphical-session
--     como ordenacao (After=). Tudo o mais que dependeria dele — gvfs, at-spi,
--     os portais — e' ativado por D-Bus sob demanda.
--  2. Faria mal no modo de duas sessoes. Com BindsTo, PARAR o nosso target
--     para o graphical-session.target inteiro — e, com o Plasma vivo ao mesmo
--     tempo, isso derrubaria os servicos DELE junto.
--
-- O que realmente importava, propagar o ambiente para o D-Bus, o proprio
-- Hyprland ja faz: ha um `systemctl --user import-environment` seguido de
-- `dbus-update-activation-environment --systemd` dentro do binario (conferido
-- nas strings de /usr/bin/Hyprland). E' por isso que os portais e o
-- xdg-desktop-portal-hyprland encontram WAYLAND_DISPLAY e a assinatura da
-- instancia sem ninguem preparar nada.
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

    -- LANCADOR (nwg-drawer, do repo oficial).
    --
    -- Residente: a primeira indexacao dos .desktop acontece agora, na
    -- inicializacao, e nao na primeira vez que ele aperta Super+Espaco.
    hl.exec_cmd(home .. "/.rice/bin/rice-drawer")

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

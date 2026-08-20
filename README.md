# rice

Ambiente autoral do Gustavo — EndeavourOS · Hyprland (ao lado do Plasma) · NVIDIA.

Uma fonte unica de verdade governa a aparencia de tudo. Um comando troca o mundo
inteiro, ao vivo, sem logout.

```
themes/<nome>.toml  ──(templates)──>  ~/.config/*  ──(hooks + OSC)──>  recarga ao vivo
```

## Uso

```bash
rice list           # temas disponiveis, com swatch de cores
rice set nocturne   # aplica
rice next / prev    # anda no ciclo
rice random         # sorteia outro
rice undo           # volta ao anterior
rice show <nome>    # imprime a paleta inteira
rice render <nome>  # renderiza sem aplicar (diagnostico)
```

## Estrutura

| Pasta | O que e' |
|---|---|
| `themes/` | **fonte unica**: paleta, vidro, parametros do shader, arte |
| `templates/` | um `.tmpl` por app consumidor; a 1a linha declara o destino |
| `hooks/` | executaveis rodados apos aplicar o tema (recarregar Hyprland, Quickshell…) |
| `bin/rice` | o motor (Python, stdlib apenas) |
| `shell/` | config Quickshell: wallpaper, barra, launcher, overlay do Jarvis |
| `art/` | PNGs dos personagens (nao versionados) |
| `state/` | tema atual e anterior (nao versionado) |

## Templates

A primeira linha declara para onde o arquivo renderizado vai:

```
#!out: ~/.config/ghostty/theme-rice
background = {{palette.bg}}
```

Placeholders sao `{{secao.chave}}` com filtros opcionais encadeados por `|`:

| Filtro | `#1A1B26` vira |
|---|---|
| *(nenhum)* | `#1A1B26` |
| `nohash` | `1A1B26` |
| `rgb` | `26, 27, 38` |
| `rgbfloat` | `0.1020, 0.1059, 0.1490` (para shaders GLSL) |
| `hypr` | `rgba(1a1b26ff)` |
| `hypr:0.8` | `rgba(1a1b26cc)` |
| `hyprsolid` | `rgb(1a1b26)` |
| `alpha:0.5` | `rgba(26, 27, 38, 0.5)` |
| `mix:#FFFFFF:0.2` | clareia 20% em direcao ao branco |
| `contrast` | `#FFFFFF` ou `#000000`, o que ler melhor sobre a cor |
| `pct` / `int` | para numeros (`glass.opacity` -> `86`) |

## Como as cores chegam a cada app

| App | Mecanismo | Recarga |
|---|---|---|
| Ghostty | `templates/ghostty.tmpl` -> `theme-rice` | **OSC 4/10/11** nos `/dev/pts` abertos — instantanea, sem reiniciar |
| starship | *nenhum* — usa nomes ANSI (`blue`, `purple`) | automatica, junto com o OSC do terminal |
| Hyprland | `templates/hypr-colors.tmpl` | hook: `hyprctl reload` |
| Quickshell | `templates/shell-theme.tmpl` (JSON) | hook: IPC, interpola em ~800ms |
| GTK / Qt | templates proprios | hook: `gsettings` / `kdeglobals` |

O truque do starship e' deliberado: como o prompt so' usa nomes de cor ANSI, e o
`rice` reescreve a paleta ANSI do terminal via OSC, o prompt acompanha o tema sem
regenerar arquivo nenhum e sem reiniciar o shell.

## Notas de hardware

**NVIDIA (GTX 1660 SUPER, driver 595 `nvidia-open`)** — o driver ja suporta explicit
sync, entao o Hyprland roda bem. Se aparecer congelamento de tela, o escape conhecido
e' desligar explicit sync em `hypr/hyprland.conf`:

```
render { explicit_sync = 0 }
```

**Bluetooth** — codecs em `~/.config/wireplumber/wireplumber.conf.d/51-bluez.conf`,
na ordem LDAC > aptX HD > aptX > AAC > SBC-XQ > SBC. O auto-switch para HFP esta
**desligado** para nao derrubar a musica para qualidade de telefone; o custo e' que
o microfone do fone BT fica indisponivel. Para reverter:

```bash
wpctl settings bluetooth.autoswitch-to-headset-profile true
```

**Shell** — `$SHELL` continua sendo `bash`, de proposito: scripts, cron, ssh e o
Claude Code nao mudam de comportamento. O `fish` e' lancado pelo Ghostty via
`command = /usr/bin/fish`. Para tornar definitivo: `chsh -s /usr/bin/fish`.

## Estado

- [x] Fase 0 — limpeza de disco, Bluetooth, repo
- [x] Fase 1 — terminal (Ghostty, fish, starship, ferramentas)
- [x] Fase 2 — Hyprland (config Lua, valida com 0 erros)
- [x] Fase 3 — Quickshell: barra, notificacoes, paineis de audio e bluetooth
- [x] Fase 4 — motor de temas (10 consumidores, gatilhos por horario e rotacao)
- [x] Fase 5 — shader wallpaper reativo (10 shaders)
- [x] Fase 6 — Jarvis (texto + push-to-talk, supervisor de seguranca)
- [x] Fase 7 — Zen Browser (falta rodar `rice-setup-zen` apos o 1o uso)
- [ ] Fase 8 — SSD / Windows (sessao dedicada, com backup)

## Atalhos

| Tecla | Acao |
|---|---|
| `Super`+`Enter` | terminal |
| `Super`+`R` | launcher |
| `Super`+`T` / `Shift`+`T` | proximo / anterior tema |
| `Super`+`A` | Jarvis por texto |
| `Super`+`V` (segurar) | Jarvis por voz |
| `Super`+`Q` | fecha janela · `Super`+`Shift`+`Q` sai |
| `Super`+`1`..`0` | workspaces |
| `Super`+`C` | historico de area de transferencia |
| `Print` | recorte de tela |

## Jarvis

```bash
jarvis "onde estao meus pdfs?"    # pergunta
jarvis --sim | --nao              # responde a uma confirmacao
jarvis --undo                     # desfaz a ultima acao de arquivo
jarvis --test                     # autoteste da camada de seguranca
```

O modelo nunca executa nada: propoe, e o supervisor decide. Leitura e busca
sao livres; qualquer alteracao em disco mostra o comando exato e espera
aprovacao; `rm`, `sudo`, `chmod` e shell arbitrario sao recusados sempre.
Tudo vai para `~/.local/share/jarvis/actions.jsonl`, com desfazer.

## Diagnostico

```bash
rice-doctor      # estado do ambiente inteiro
```

## Ver o ambiente sem trocar de sessao

```bash
rice-shot saida.png                       # a barra, no tema atual
rice-shot menu.png gojo apps toggle       # troca de tema e abre um painel
rice-shot energia.png "" power toggle
```

Fotografa o shell de verdade — os mesmos `shell/*.qml` da sessao — sem o
usuario sair do que esta fazendo.

Nao e' o Hyprland aninhado, e nao e' por falta de tentar. O compositor filho
aparece como janela dentro do KWin, mas o KWin suspende os frame callbacks
dela, e um compositor que nao recebe frame callback nao renderiza: `grim` e
`wf-recorder` esperam um quadro que nunca chega, mesmo com a janela ativa,
visivel e com DPMS ligado. Empilhar outro compositor por baixo tambem nao
resolve — sway e weston expoem `xdg_wm_base` v5 e o aquamarine exige v6, entao
o Hyprland aborta em `CBackend::create()`; e esta versao nao tem backend
headless.

O que destrava e' notar que o SHELL nao depende do Hyprland — depende de
layer-shell. O sway em modo headless tem layer-shell, nao tem janela para
ficar oculta (entao sempre renderiza) e implementa `wlr-screencopy`. O
Quickshell roda dentro dele igual a sessao real.

    sway (headless, sem tela)  ->  quickshell  ->  grim

Fica de fora so' o que vem do Hyprland: workspaces e lista de janelas, cuja
capsula aparece vazia. Todo o resto e' fiel — inclusive o wallpaper com shader,
que e' como os shaders foram calibrados.

Para apps que nao sao do shell (Dolphin, por exemplo), o caminho e' um X
virtual, que tambem nao toca a sessao do usuario:

```bash
Xvfb :99 -screen 0 1500x950x24 &
DISPLAY=:99 QT_QPA_PLATFORM=xcb QT_QPA_PLATFORMTHEME=kde dolphin ~ &
DISPLAY=:99 import -window root tela.png
```

## Gerenciador de arquivos

```bash
rice-setup-dolphin      # roda uma vez
```

O Dolphin sai de fabrica na vista de detalhes, com icones de 16px e nenhuma
previa ligada — e' isso, e nao o tema, que faz as pastas parecerem retangulos.
Os geradores de miniatura ja' vem instalados no EndeavourOS; ninguem os liga.

As CORES continuam vindo do motor de temas pelo `kdeglobals`. O tema de ICONES
tambem: o hook `22-appearance` escolhe a variante do Colloid pelo matiz do
acento, entao com Sukuna as pastas ficam vermelhas, com Gojo azuis, com Nature
Green verdes.

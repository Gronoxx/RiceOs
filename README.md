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
- [ ] Fase 3 — Quickshell (barra, launcher, notificacoes)
- [ ] Fase 4 — motor de temas completo (GTK, Qt, Zen, gatilhos automaticos)
- [ ] Fase 5 — shader wallpaper reativo
- [ ] Fase 6 — Jarvis
- [ ] Fase 7 — Zen Browser
- [ ] Fase 8 — SSD / Windows (sessao dedicada, com backup)

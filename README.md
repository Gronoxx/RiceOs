# rice

*Versão em português: [README.pt-BR.md](README.pt-BR.md)*

A declarative configuration system for a Linux desktop. A single source of truth
describes the appearance of every program in the session, and one command applies
it to the running system without a logout.

```
themes/<name>.toml  ──(templates)──>  ~/.config/*  ──(hooks + OSC)──>  live reload
```

The target is a workstation running EndeavourOS with Hyprland on NVIDIA. The code
is written for one machine and says so, rather than pretending to be a
distribution.

## The model

Configuration flows in one direction, through three stages that never write back.

**Source of truth.** Each theme is a single TOML file holding the palette, the
glass opacity, the shader parameters and the artwork reference. There are six
themes. Nothing else in the repository stores a color.

**Template layer.** Thirteen templates, one per consuming program. The first line
of each template declares its own destination, so adding a program means adding a
file and nothing else:

```
#!out: ~/.config/ghostty/theme-rice
background = {{palette.bg}}
```

Placeholders take the form `{{section.key}}` with filters chained by `|`. The
filter set exists because each program wants the same color in a different
notation:

| Filter | `#1A1B26` becomes |
|---|---|
| *(none)* | `#1A1B26` |
| `nohash` | `1A1B26` |
| `rgb` | `26, 27, 38` |
| `rgbfloat` | `0.1020, 0.1059, 0.1490` (GLSL shaders) |
| `hypr` | `rgba(1a1b26ff)` |
| `alpha:0.5` | `rgba(26, 27, 38, 0.5)` |
| `mix:#FFFFFF:0.2` | lightens 20 percent toward white |
| `contrast` | `#FFFFFF` or `#000000`, whichever reads better on the color |

**Ordered hooks.** Eight executables run after rendering, in a fixed order, each
responsible for making one subsystem notice the change. Order matters: the
compositor has to reload before the shell asks it for the new layer rules.

## The engine

`bin/rice` is 464 lines of Python using the standard library only. No template
engine, no color library, no dependency to install. That constraint was chosen so
the system keeps working after an upgrade breaks something unrelated, which is the
common failure mode of a desktop assembled from packages.

```bash
rice list           # available themes, with color swatches
rice set ember      # apply
rice next / prev    # walk the cycle
rice undo           # return to the previous theme
rice render <name>  # render without applying, for diagnosis
```

## Live reload without a logout

Each program is reloaded by the cheapest mechanism it supports, not by a uniform
restart.

| Program | Mechanism | Reload |
|---|---|---|
| Ghostty | rendered theme file | OSC 4/10/11 written to every open pseudo terminal, instant |
| starship | none, the prompt uses ANSI color names | follows the terminal, no file regenerated |
| Hyprland | rendered color file | `hyprctl reload` |
| Quickshell | rendered JSON | IPC, interpolates over roughly 800 ms |
| GTK and Qt | own templates | `gsettings` and `kdeglobals` |

The starship case is deliberate rather than accidental. Because the prompt refers
only to ANSI color names, and because `rice` rewrites the terminal ANSI palette
through OSC escape sequences, the prompt follows a theme change with no file
regenerated and no shell restarted.

## The desktop shell

The panel, the launcher, the notifications, the window switcher, the power menu,
the lock screen overlay and the animated wallpaper are one **Quickshell** program: 41 QML files
sharing a single theme object, so a theme change moves the whole environment on
the same curve and duration.

The wallpaper layer runs six GLSL fragment shaders compiled through `qsb` for
several backends. The shaders read their parameters from the theme file, which is
why a theme can change not only colors but motion.

## Research tooling

Two subsystems exist because the machine is used for graduate work, and they are
the reason the repository is more than appearance.

**Thesis vault CLI.** `tese` reads a decision register kept in a separate Obsidian
vault and reports what is pending, what is overdue, and what the last working
session left unfinished. Closing a decision used to require opening the file,
finding one row among many, editing a cell and committing. That cost is why
decisions accumulated. The command reduces it to one line.

**Multi model deliberation.** `torneio` runs a structured deliberation over a
thesis decision using several language models as jurors, then stops and writes a
final document for a human to ratify. Nothing reaches the decision register
without that human act.

The privacy design is the interesting part. Briefings are generated at a chosen
abstraction level, classified green, yellow or red, and a red classification makes
the code refuse every external transport rather than trusting discipline. Literal
substitution runs before anything leaves the machine, and a second process
without repository access then tries to reconstruct institution, person and
finding from the sanitized text. A blocking verdict stops the send. None of those
layers is treated as a guarantee: they exist so that reading the text before
sending it is feasible, and the reading is the guarantee.

Both subsystems read their private data from outside the repository. Real names
live in `~/.config/rice/torneio-identidades.toml` and application deadlines in
`~/.config/rice/thesis-prazos.toml`, both with permission 600. A file whose
purpose is to protect a name cannot be the file that publishes it. What is
versioned is the rule and the format, so `torneio/sanitizar.toml` carries
patterns and `thesis/prazos.example.toml` carries fictional entries. The two
differ in what a missing file means. The sanitizer fails closed, because without
the substitution list it would leak. The deadline reporter warns and keeps
working, because it publishes nothing.

## Diagnostics

`rice-doctor` checks the environment in one pass and prints a single line of
totals: generated configuration files present, shaders compiled, compositor and
shell running, title bar plugin loaded, local model service reachable, free video
memory against what the local model needs, and whether any secret sits in plain
text where it should not.

## Layout

| Directory | Contents |
|---|---|
| `themes/` | source of truth: palette, glass, shader parameters, artwork |
| `templates/` | one template per consuming program, destination on the first line |
| `hooks/` | executables run after applying a theme |
| `bin/` | the engine and 20 companion commands |
| `shell/` | Quickshell configuration: wallpaper, panel, launcher, switcher |
| `torneio/` | multi model deliberation over thesis decisions |
| `thesis/` | vault reporting commands |

## Scope

This is a working environment, not a framework. Paths, hardware notes and
hardware specific workarounds refer to one machine, and the comments in the source
say which measurement produced each decision. Read it as an engineering record.

## License

Apache License 2.0. See [LICENSE](LICENSE).

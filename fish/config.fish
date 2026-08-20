# fish — sessao interativa. Versionado em ~/.rice/fish/config.fish
#
# bash continua sendo o shell de scripts: todo arquivo com shebang
# `#!/bin/bash` roda igual. Isto aqui so' governa o prompt interativo.

# ---------------------------------------------------------------- PATH
fish_add_path -g ~/.rice/bin
fish_add_path -g ~/.rice/jarvis/bin
fish_add_path -g ~/.local/bin

# ---------------------------------------------------------------- ambiente
set -gx EDITOR nano
set -gx VISUAL nano
set -gx PAGER less
set -gx LESS '-R --mouse'
set -gx MANROFFOPT '-c'
set -gx MANPAGER 'sh -c "col -bx | bat -l man -p"'

# Wayland / NVIDIA — vale para apps lancados do terminal
set -gx MOZ_ENABLE_WAYLAND 1
set -gx ELECTRON_OZONE_PLATFORM_HINT auto
set -gx LIBVA_DRIVER_NAME nvidia
set -gx __GLX_VENDOR_LIBRARY_NAME nvidia

# ---------------------------------------------------------------- aparencia
set -g fish_greeting                      # sem banner de boas-vindas
set -g fish_key_bindings fish_default_key_bindings

# ---------------------------------------------------------------- ls / arquivos
alias ls  'eza --group-directories-first --icons=auto'
alias ll  'eza -l --group-directories-first --icons=auto --git --time-style=relative'
alias la  'eza -la --group-directories-first --icons=auto --git --time-style=relative'
alias lt  'eza --tree --level=2 --icons=auto --group-directories-first'
alias ltt 'eza --tree --level=4 --icons=auto --group-directories-first'

alias cat  'bat --style=plain --paging=never'
alias catn 'bat --style=numbers,changes --paging=never'
alias less 'bat --style=plain'

alias du 'dust'
alias df 'duf'
alias top 'btop'
alias grep 'rg'

# ---------------------------------------------------------------- git
alias g   'git'
alias gs  'git status --short --branch'
alias gd  'git diff'
alias gds 'git diff --staged'
alias ga  'git add'
alias gc  'git commit'
alias gp  'git push'
alias gl  'git log --oneline --graph --decorate -20'
alias lg  'lazygit'

# ---------------------------------------------------------------- ambiente
alias t     'rice'
alias tp    'tese pendencias'
alias tr    'tese retomar'
alias tn    'rice next'
alias reload 'exec fish'

# ---------------------------------------------------------------- funcoes
function mkcd --description 'cria a pasta e entra nela'
    mkdir -p $argv[1]; and cd $argv[1]
end

function ff --description 'busca arquivo com fzf e abre no editor'
    set -l file (fd --type f --hidden --exclude .git | fzf --preview 'bat --color=always --style=numbers {}')
    test -n "$file"; and $EDITOR $file
end

function fcd --description 'busca pasta com fzf e entra'
    set -l dir (fd --type d --hidden --exclude .git | fzf --preview 'eza --tree --level=2 --icons=always {}')
    test -n "$dir"; and cd $dir
end

function extract --description 'extrai qualquer arquivo comprimido'
    for file in $argv
        if not test -f $file
            echo "extract: $file nao e' um arquivo"; continue
        end
        switch $file
            case '*.tar.bz2' '*.tbz2'; tar xjf $file
            case '*.tar.gz' '*.tgz';   tar xzf $file
            case '*.tar.xz' '*.txz';   tar xJf $file
            case '*.tar.zst';          tar --zstd -xf $file
            case '*.tar';              tar xf $file
            case '*.bz2';              bunzip2 $file
            case '*.gz';               gunzip $file
            case '*.zip';              unzip $file
            case '*.7z';               7z x $file
            case '*.rar';              unrar x $file
            case '*';                  echo "extract: formato desconhecido: $file"
        end
    end
end

# ---------------------------------------------------------------- integracoes
if type -q starship
    starship init fish | source
end

if type -q zoxide
    zoxide init fish --cmd cd | source
end

if type -q fzf
    fzf --fish | source
    set -gx FZF_DEFAULT_OPTS '--height 45% --layout=reverse --border=rounded --info=inline'
    set -gx FZF_DEFAULT_COMMAND 'fd --type f --hidden --exclude .git'
end

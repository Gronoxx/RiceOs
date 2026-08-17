#!/usr/bin/env bash
# Compila os shaders de wallpaper para .qsb, o formato que o Qt 6 consome.
#
# GLSL nao tem #include, entao montamos cada shader concatenando:
#     lib/header.glsl  +  lib/noise.glsl  +  src/<nome>.frag
# O resultado vai para build/<nome>.frag e dali para compiled/<nome>.frag.qsb.
#
# Uso:  ./build.sh            compila todos
#       ./build.sh aurora     compila so' um

set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"

# O qt6-shadertools instala o qsb fora do PATH no Arch.
QSB=$(command -v qsb || true)
: "${QSB:=/usr/lib/qt6/bin/qsb}"
if [ ! -x "$QSB" ]; then
    echo "erro: 'qsb' nao encontrado. instale:  sudo pacman -S qt6-shadertools" >&2
    exit 1
fi

mkdir -p build compiled

targets=()
if [ $# -gt 0 ]; then
    for name in "$@"; do targets+=("src/${name%.frag}.frag"); done
else
    while IFS= read -r f; do targets+=("$f"); done < <(find src -name '*.frag' | sort)
fi

failed=0
for src in "${targets[@]}"; do
    name=$(basename "$src" .frag)
    merged="build/$name.frag"
    out="compiled/$name.frag.qsb"

    cat lib/header.glsl lib/noise.glsl lib/art.glsl "$src" > "$merged"

    # --glsl 100es,120,150 cobre o range que o RHI do Qt pode pedir;
    # --qt6 embute tambem SPIR-V para o backend Vulkan.
    if "$QSB" --glsl "100es,120,150" --hlsl 50 --msl 12 -o "$out" "$merged" 2>build/"$name".log; then
        printf "  OK    %-14s -> %s\n" "$name" "$out"
    else
        printf "  FALHA %-14s (veja build/%s.log)\n" "$name" "$name"
        sed 's/^/          /' build/"$name".log | head -12
        failed=$((failed + 1))
    fi
done

echo
if [ "$failed" -gt 0 ]; then
    echo "$failed shader(s) falharam."
    exit 1
fi
echo "todos os shaders compilados."

#!/usr/bin/env bash
# Exporta el juego a web.
#   exportar.sh <carpeta del repo> <carpeta de salida> <canal: estable|prueba> <rama> <commit>
# Antes de exportar escribe en game/build_info.gd qué versión es (se ve en una esquina del
# juego). Las dos se pueden instalar como app (pantalla completa en el móvil); la de prueba
# se llama «Gastrópolis Prueba» y guarda sus partidas en otra carpeta, para que su app, su
# caché y sus partidas no se mezclen con las estables.
set -euo pipefail
SRC=$1 OUT=$2 CHANNEL=$3 BRANCH=$4 SHA=$5
GODOT=${GODOT:-godot}
GAME="$SRC/game"
SHORT=${SHA:0:7}
DATE=$(TZ=Europe/Madrid date '+%d/%m %H:%M')
SAFE_BRANCH=$(printf '%s' "$BRANCH" | tr -d '"\\|')

if [ -f "$GAME/build_info.gd" ]; then
  sed -i \
    -e "s|^const CHANNEL := .*|const CHANNEL := \"$CHANNEL\"|" \
    -e "s|^const BRANCH := .*|const BRANCH := \"$SAFE_BRANCH\"|" \
    -e "s|^const COMMIT := .*|const COMMIT := \"$SHORT\"|" \
    -e "s|^const DATE := .*|const DATE := \"$DATE\"|" \
    "$GAME/build_info.gd"
fi
if [ "$CHANNEL" != "estable" ]; then
  # Godot usa los 16 primeros caracteres del nombre para la caché de la app: deben ser
  # distintos de los de la estable.
  sed -i \
    -e 's/^config\/name=.*/config\/name="Gastrópolis Prueba"/' \
    -e 's/^config\/custom_user_dir_name=.*/config\/custom_user_dir_name="gastropolis_prueba"/' \
    "$GAME/project.godot"
fi

"$GODOT" --headless --path "$GAME" --import
mkdir -p "$OUT"
# Los archivos llevan el commit en el nombre: así el navegador (sobre todo el del móvil)
# nunca sirve el juego de una versión anterior desde su caché.
NAME="juego-$SHORT"
"$GODOT" --headless --path "$GAME" --export-release "Web" "$(realpath "$OUT")/$NAME.html"
test -f "$OUT/$NAME.html"
cp "$OUT/$NAME.html" "$OUT/index.html"
# La app instalada debe abrir siempre index.html (la versión más reciente), no el archivo
# con el commit de cuando se instaló, que desaparece en la siguiente publicación.
if [ -f "$OUT/$NAME.manifest.json" ]; then
  sed -i -E 's|"start_url"[[:space:]]*:[[:space:]]*"[^"]*"|"start_url":"./"|' "$OUT/$NAME.manifest.json"
  grep -q '"start_url":"./"' "$OUT/$NAME.manifest.json"
fi
# La app instalada debe enseñar siempre la última publicación (ver service_worker.py).
if [ -f "$OUT/$NAME.service.worker.js" ]; then
  python3 "$(dirname "$0")/service_worker.py" "$OUT/$NAME.service.worker.js"
fi
printf '%s\n%s\n%s\n' "$SAFE_BRANCH" "$SHORT" "$DATE" > "$OUT/version.txt"

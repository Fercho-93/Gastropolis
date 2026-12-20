#!/usr/bin/env bash
# Publica en la rama gh-pages (de ahí sirve GitHub Pages):
#   --raiz <carpeta>               la versión estable, en la raíz de la web
#   --prueba <nombre> <carpeta>    una versión de prueba, en pruebas/<nombre>/ y, copiada, en
#                                  pruebas/ultima/ (dirección fija para instalarla como app)
#   --quitar <nombre>              borra pruebas/<nombre>/
# Además borra las versiones de prueba de ramas que ya no existen y rehace pruebas/index.html.
# gh-pages se guarda siempre como un único commit (no acumula historial de builds) y, si
# otra publicación se cruza, se reintenta.
set -euo pipefail
# PAGES_REMOTE permite probar el script contra un repositorio local.
REMOTE=${PAGES_REMOTE:-"https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"}
ROOT_DIR="" ; declare -A ADD=() ; REMOVE=()
while [ $# -gt 0 ]; do
  case "$1" in
    --raiz) ROOT_DIR=$(realpath "$2"); shift 2 ;;
    --prueba) ADD["$2"]=$(realpath "$3"); shift 3 ;;
    --quitar) REMOVE+=("$2"); shift 2 ;;
    *) echo "Opción desconocida: $1"; exit 1 ;;
  esac
done

slug() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9._-]/-/g'; }

for attempt in 1 2 3 4 5; do
  rm -rf site
  if git ls-remote --exit-code --heads "$REMOTE" gh-pages >/dev/null; then
    git clone -q --depth 1 --branch gh-pages "$REMOTE" site
    OLD=$(git -C site rev-parse HEAD)
  else
    mkdir site && git -C site init -q -b gh-pages && git -C site remote add origin "$REMOTE"
    OLD=""
  fi

  if [ -n "$ROOT_DIR" ]; then
    find site -mindepth 1 -maxdepth 1 ! -name .git ! -name pruebas -exec rm -rf {} +
    cp -r "$ROOT_DIR"/. site/
  fi
  mkdir -p site/pruebas
  for name in "${!ADD[@]}"; do
    for dest in "$name" ultima; do
      rm -rf "site/pruebas/$dest" && mkdir -p "site/pruebas/$dest"
      cp -r "${ADD[$name]}"/. "site/pruebas/$dest/"
    done
  done
  for name in "${REMOVE[@]}"; do rm -rf "site/pruebas/$name"; done

  # Versiones de prueba de ramas borradas: fuera.
  declare -A ALIVE=()
  while read -r ref; do ALIVE["$(slug "${ref#refs/heads/}")"]=1; done \
    < <(git ls-remote --heads "$REMOTE" | awk '{print $2}')
  for dir in site/pruebas/*/; do
    [ -d "$dir" ] || continue
    name=$(basename "$dir")
    [ "$name" = ultima ] || [ -n "${ALIVE[$name]:-}" ] || rm -rf "$dir"
  done

  # Índice de versiones de prueba.
  {
    echo '<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
    echo '<title>Gastrópolis · versiones de prueba</title><style>body{font-family:system-ui,sans-serif;max-width:720px;margin:2em auto;padding:0 1em;color:#24324d}a{color:#2f6fc4}li{margin:.8em 0}small{color:#6b778c}</style></head><body>'
    echo '<h1>Gastrópolis · versiones de prueba</h1><p><a href="../">Versión estable</a></p>'
    if [ -f site/pruebas/ultima/version.txt ]; then
      mapfile -t info < site/pruebas/ultima/version.txt
      echo "<p><b><a href=\"ultima/\">Última versión de prueba</a></b> (${info[0]} · ${info[1]} · ${info[2]})<br>"
      echo '<small>Dirección fija: instálala una vez como app («Compartir → Añadir a pantalla de inicio») y abrirá siempre la última prueba subida, a pantalla completa.</small></p>'
    fi
    echo '<h2>Por rama</h2><ul>'
    for dir in site/pruebas/*/; do
      [ -f "$dir/version.txt" ] || continue
      name=$(basename "$dir")
      [ "$name" = ultima ] && continue
      mapfile -t info < "$dir/version.txt"
      echo "<li><a href=\"$name/\">${info[0]}</a><br><small>commit ${info[1]} · ${info[2]}</small></li>"
    done
    echo '</ul></body></html>'
  } > site/pruebas/index.html

  # Página de «no encontrado»: una app instalada en el móvil puede tener guardada una
  # dirección vieja (p. ej. juego-<commit>.html de una publicación anterior, que ya no
  # existe porque cada publicación rehace la web). En vez del 404 de GitHub, se lleva a la
  # versión que toca: la de prueba de esa rama, si sigue publicada; si no, la última de
  # prueba (para las de prueba) o la estable.
  cat > site/404.html <<'HTML'
<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Gastrópolis</title><style>body{font-family:system-ui,sans-serif;background:#24324d;color:#fff;text-align:center;padding-top:30vh}a{color:#9cc3ff}</style></head><body>
<p>Abriendo Gastrópolis…</p><p><small><a id="ir" href="/">Si no se abre, toca aquí</a></small></p>
<script>
(function () {
  var parts = location.pathname.split('/');
  var base = '/' + (parts[1] || '') + '/';
  var i = parts.indexOf('pruebas');
  var go = function (url) { document.getElementById('ir').href = url; location.replace(url); };
  if (i < 0 || !parts[i + 1]) { go(base); return; }
  var branch = base + 'pruebas/' + parts[i + 1] + '/';
  fetch(branch + 'version.txt', { cache: 'no-store' })
    .then(function (r) { go(r.ok ? branch : base + 'pruebas/ultima/'); })
    .catch(function () { go(base + 'pruebas/ultima/'); });
})();
</script></body></html>
HTML
  touch site/.nojekyll

  cd site
  git checkout -q --orphan publicado
  git add -A
  git -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
    commit -q -m "Publicación ${GITHUB_SHA:0:7}"
  if git push -q --force-with-lease="gh-pages:$OLD" origin publicado:gh-pages; then
    echo "Publicado en gh-pages."
    # Lo que sube el robot de GitHub Actions no dispara solo la web: se pide expresamente.
    if [ -z "${PAGES_REMOTE:-}" ]; then
      if gh api -X POST "repos/$GITHUB_REPOSITORY/pages/builds" --jq '.status' ; then
        echo "GitHub Pages está actualizando la web."
      else
        echo "::warning::No se pudo pedir a GitHub Pages que actualice la web. Comprueba en Settings → Pages que la fuente sea «Deploy from a branch», rama gh-pages, carpeta / (root)."
      fi
    fi
    exit 0
  fi
  cd ..
  echo "Otra publicación se ha cruzado; reintento ($attempt)."
  sleep $((attempt * 5))
done
echo "No se pudo publicar en gh-pages."
exit 1

#!/usr/bin/env bash
# Deja (o actualiza) en el pull request abierto de una rama el enlace a su versión de prueba.
#   comentar.sh <rama> <url> <commit corto>
set -euo pipefail
BRANCH=$1 URL=$2 SHORT=$3
MARK='<!-- version-de-prueba -->'
BODY="$MARK
### 🎮 Versión de prueba
**[Abrir en el móvil]($URL)** · commit \`$SHORT\`

Tarda un minuto en estar disponible tras cada subida. En el juego, la esquina de abajo a la izquierda dice qué versión estás viendo (debe incluir \`$SHORT\`), y el botón **Pruebas** del borde izquierdo abre el menú de pruebas.

Si tienes instalada la app **Gastrópolis Prueba** (pantalla completa), abre siempre la última prueba subida: esta, mientras no se suba otra rama.
Todas las versiones de prueba: [lista](${URL%/*/}/)"

PRS=$(gh api "repos/$GITHUB_REPOSITORY/pulls?state=open&head=$GITHUB_REPOSITORY_OWNER:$BRANCH" --jq '.[].number')
for pr in $PRS; do
  ID=$(gh api "repos/$GITHUB_REPOSITORY/issues/$pr/comments?per_page=100" \
    --jq "[.[] | select(.user.login == \"github-actions[bot]\" and (.body | contains(\"$MARK\")))][0].id // empty")
  if [ -n "$ID" ]; then
    gh api -X PATCH "repos/$GITHUB_REPOSITORY/issues/comments/$ID" -f body="$BODY" > /dev/null
  else
    gh api "repos/$GITHUB_REPOSITORY/issues/$pr/comments" -f body="$BODY" > /dev/null
  fi
  echo "Enlace actualizado en el PR #$pr"
done

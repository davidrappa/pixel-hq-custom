#!/bin/bash
# Confere se o Pixel HQ instalado no Herdr é idêntico ao main deste fork no GitHub.
#
#   scripts/verificar-pixel-hq.sh            compara com origin/main (busca o GitHub antes)
#   scripts/verificar-pixel-hq.sh <ref>      compara com outro commit, branch ou tag
#
# Só lê: não altera nada no Herdr nem no repositório (além do `git fetch`).
# Sai com código 0 quando está tudo igual e 1 quando acha qualquer diferença.
set -u

REPO="$(cd "$(dirname "$0")/.." && pwd)"
HERDR="${HERDR_APP_HOME:-$HOME/.config/herdr-app}"
REF="${1:-origin/main}"
SCOPE='^(layouts/pixel-hq\.(json|svg)|themes/pixel-hq\.json|mods/company-[a-z-]+/)'
cd "$REPO" || exit 2

if [ "$REF" = "origin/main" ]; then
  git fetch -q origin 2>/dev/null || echo "⚠️  Não consegui acessar o GitHub; comparando com o origin/main que já está no clone."
fi
SHA="$(git rev-parse --short "$REF" 2>/dev/null)" || { echo "Ref inválida: $REF"; exit 2; }
echo "Pixel HQ instalado em $HERDR"
echo "comparado com $REF ($SHA) de $(git remote get-url origin)"
echo

problems=0
files=0
expected="$(git ls-tree -r --name-only "$REF" | grep -E "$SCOPE")"

# 1. Cada arquivo do fork precisa existir no Herdr com o mesmo conteúdo.
while IFS= read -r f; do
  [ -n "$f" ] || continue
  files=$((files + 1))
  t="$HERDR/$f"
  if [ ! -f "$t" ]; then
    # O atualizador não instala READMEs nem imagens .png: faltar um deles não é problema.
    case "$f" in *README.md|*.png) continue ;; esac
    echo "❌ faltando no Herdr: $f"; problems=$((problems + 1))
  elif ! git show "$REF:$f" | cmp -s - "$t"; then
    echo "❌ alterado no Herdr: $f"; problems=$((problems + 1))
  fi
done <<< "$expected"

# 2. Nada a mais nos mods do Pixel HQ (os tipos que o Herdr gera para editores não contam).
for t in "$HERDR"/mods/company-*; do
  [ -e "$t" ] || continue
  while IFS= read -r p; do
    rel="${p#$HERDR/}"
    case "$(basename "$rel")" in gpui-kit.d.ts|jsconfig.json|.DS_Store) continue ;; esac
    if ! grep -qxF "$rel" <<< "$expected"; then
      echo "❌ arquivo a mais no Herdr: $rel"; problems=$((problems + 1))
    fi
  done < <(find "$t" -type f)
done

# 3. O statusLine que o Claude Code roda a cada resposta.
SL="$HOME/.claude/pixel-hq-statusline.sh"
if [ -f "$SL" ]; then
  if git show "$REF:mods/company-agents/claude-statusline.sh" | cmp -s - "$SL"; then
    echo "✅ statusLine do Claude (~/.claude/pixel-hq-statusline.sh) igual ao do fork"
  else
    echo "❌ statusLine do Claude (~/.claude/pixel-hq-statusline.sh) diferente do fork"; problems=$((problems + 1))
  fi
fi

echo
if [ "$problems" -eq 0 ]; then
  echo "✅ Tudo certo: $files arquivos do Pixel HQ idênticos ao fork."
  exit 0
fi
echo "⚠️  $problems diferença(s). Nada foi alterado; peça para revisar antes de mexer."
exit 1

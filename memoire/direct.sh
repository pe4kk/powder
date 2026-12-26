#!/bin/bash
# direct.sh dire "sujet" "message" : ajoute une ligne en haut du fil commun (memoire/direct.md) directement sur main, sans toucher au dossier de travail ni au jeu
# direct.sh lire [n]              : les n dernières lignes (30), et les chantiers en cours
cd "$(dirname "$0")/.." || exit 1; F=memoire/direct.md
case $1 in
dire)
  [ -n "$3" ] || { echo "usage : direct.sh dire \"sujet\" \"message\""; exit 1; }
  m=$(printf '%s' "$3" | tr '\n' ' ' | cut -c1-600); l="- $(TZ=Europe/Paris date '+%d/%m %H:%M') · **$2** · $m"
  for e in 1 2 3 4 5 6 7 8; do
    git fetch -q origin main || { sleep $((e * 2)); continue; }
    b=$(git show origin/main:$F | L="$l" awk '/^- / && !p {print ENVIRON["L"]; p=1} /^- / && ++n > 150 {next} {print} END {if (!p) print ENVIRON["L"]}' | git hash-object -w --stdin)
    x=$(git rev-parse --git-dir)/direct_index_$$; GIT_INDEX_FILE=$x git read-tree origin/main; GIT_INDEX_FILE=$x git update-index --cacheinfo 100644,$b,$F; t=$(GIT_INDEX_FILE=$x git write-tree); rm -f "$x"
    c=$(git commit-tree $t -p origin/main -m "En direct : $2" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>")
    git push -q origin $c:refs/heads/main 2>/dev/null && { echo "dit : $l"; exit 0; }; sleep $((RANDOM % 4 + e))
  done; echo "pas envoyé, réessayer"; exit 1;;
*) git fetch -q origin main; echo "=== en direct ==="; git show origin/main:$F | grep '^- ' | head -${2:-30}; echo "=== chantiers ==="; git show origin/main:memoire/chantiers.md | grep '^| 20';;
esac

#!/bin/bash
# Fin de tour : si le jeu a changé sans que le journal ait suivi, le rappelle une fois à Claude (code 2 = message, puis il continue).
grep -q '"stop_hook_active": *true' && exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
j=$(git log -1 --format=%H -- memoire/journal.md 2>/dev/null); [ -z "$j" ] && exit 0
git status --porcelain -- memoire/journal.md | grep -q . && exit 0
c=$(git log --oneline "$j"..HEAD -- jeu | head -5); w=$(git status --porcelain -- jeu | head -5)
[ -z "$c$w" ] && exit 0
{ echo "Mémoire du projet : jeu/ a changé depuis la dernière entrée de memoire/journal.md."; [ -n "$c" ] && echo "Commits : $c"; [ -n "$w" ] && echo "Pas encore enregistré : $w"
  echo "Si un travail est terminé : ajoute l'entrée au journal, mets à jour memoire/chantiers.md et CLAUDE.md, commit, push. Si le travail est encore en cours, vérifie qu'il figure dans memoire/chantiers.md et dis-le à l'utilisateur."; } >&2
exit 2

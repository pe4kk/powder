#!/bin/bash
# Début de conversation : montre les chantiers en cours et le journal, dans leur version la plus récente (origin/main).
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
timeout 40 git fetch -q origin main 2>/dev/null; R=origin/main; git rev-parse -q --verify $R >/dev/null || R=HEAD
n=$(git rev-list --count HEAD..$R -- 2>/dev/null || echo 0)
[ "$n" -gt 0 ] && echo "ATTENTION : cette copie a $n commit(s) de retard sur main. Faire « git merge --no-edit origin/main » avant de travailler."
echo "=== memoire/chantiers.md (main) ==="; git show $R:memoire/chantiers.md 2>/dev/null
echo "=== memoire/direct.md (fil commun, dernières lignes) ==="; git show $R:memoire/direct.md 2>/dev/null | grep "^- " | head -15
echo "=== memoire/journal.md (main, début) ==="; git show $R:memoire/journal.md 2>/dev/null | head -45
exit 0

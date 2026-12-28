#!/bin/bash
# publier.sh DOSSIER : prépare la version que Powder.exe ira chercher (voir lanceur/README.md).
# Part du dernier commit, pas des fichiers en cours. DOSSIER : copie de la branche « telechargement », ou un dossier vide. Ne met rien en ligne : c'est « git push » dans DOSSIER qui publie.
set -e
R=$(cd "$(dirname "$0")/../.." && pwd); GODOT=${GODOT:-godot}; mkdir -p "$1"; D=$(cd "$1" && pwd); T=$(mktemp -d); W=$T/w
V=$(git -C "$R" show HEAD:VERSION | tr -d "[:space:]"); [[ $V =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Le fichier VERSION doit contenir trois nombres, comme 0.1.0"; exit 1; }; trap 'git -C "$R" worktree remove --force "$W" 2>/dev/null; rm -rf "$T"' EXIT
git -C "$R" worktree add -q --detach "$W" HEAD; if [ -d "$R/jeu/.godot" ]; then cp -r "$R/jeu/.godot" "$W/jeu/"; fi
cp "$R/lanceur/logo_grand.png" "$W/jeu/logo.png"
# logo et numéro de version : seulement dans la version publiée, pour ne pas toucher au project.godot de l'utilisateur
python3 - "$W/jeu/project.godot" "$V" <<'P'
import sys
p, v = sys.argv[1:]; t = open(p, encoding="utf8").read(); a = 'config/name="Powder"\n'; assert t.count(a) == 1
open(p, "w", encoding="utf8").write(t.replace(a, a + 'config/version="%s"\nconfig/icon="res://logo.png"\nboot_splash/image="res://logo.png"\nboot_splash/fullsize=false\nboot_splash/bg_color=Color(0.0706, 0.1569, 0.2902, 1)\n' % v))
P
"$GODOT" --headless --path "$W/jeu" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$W/jeu" --export-pack Windows "$T/jeu.pck" 2>&1 | grep -E "ERROR" || true
test -s "$T/jeu.pck"; python3 "$R/lanceur/publier.py" "$T/jeu.pck" "$D" "$V" ${LANCEUR:+--lanceur "$LANCEUR"}

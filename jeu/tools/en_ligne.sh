#!/bin/bash
# en_ligne.sh DOSSIER : publie pour de bon la dernière version de main. DOSSIER : dossier de travail (500 Mo), gardé d'une fois à l'autre si possible.
# Numéro : fichier VERSION à la racine, à augmenter dans le commit livré (0.1.0 → 0.1.1 petite mise à jour, 0.2.0 grosse) ; le même numéro n'est jamais publié deux fois.
# Récupère la branche « telechargement », prépare la version (publier.sh), l'envoie. LANCEUR=chemin/Powder.exe seulement si lanceur/ a changé. ESSAI=1 : tout, sauf l'envoi.
set -e
R=$(cd "$(dirname "$0")/../.." && pwd); D=$1; B=telechargement; URL=$(git -C "$R" remote get-url origin)
git -C "$R" fetch -q origin main; [ "$(git -C "$R" rev-parse HEAD^{tree})" = "$(git -C "$R" rev-parse origin/main^{tree})" ] || { echo "La copie n'est pas la même que main : livrer sur main d'abord."; exit 1; }
if [ -d "$D/.git" ]; then git -C "$D" fetch -q --depth 1 origin $B; git -C "$D" reset -q --hard FETCH_HEAD; git -C "$D" clean -fdq; else git clone -q --depth 1 --single-branch -b $B "$URL" "$D"; fi
lire() { python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['version'])" "$D/version.json" 2>/dev/null || true; }
[ "$(lire)" != "$(tr -d "[:space:]" < "$R/VERSION")" ] || { echo "La version $(lire) est déjà en ligne : augmenter le fichier VERSION d'abord."; exit 1; }
"$R/jeu/tools/publier.sh" "$D"; V=$(lire)
cd "$D"; git add -A; git -c user.name="$(git -C "$R" log -1 --format=%an)" -c user.email="$(git -C "$R" log -1 --format=%ae)" commit -qm "Version $V"
if [ -n "$ESSAI" ]; then git show --stat HEAD | tail -5; git reset -q --hard HEAD~1; else git push -q origin HEAD:$B; echo "En ligne : version $V (visible dans cinq minutes au plus)"; fi

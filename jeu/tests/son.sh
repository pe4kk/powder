#!/bin/bash
# son.sh dossier ["situation situation…" …] : enregistre les situations (3 groupes à la fois) dans dossier/*.wav, avec la vitesse dans dossier/*.csv ; puis tools/ecoute.py dossier/*.wav
. "$(dirname "$0")/env.sh"; mkdir -p "$1"
[ $# -gt 1 ] && GROUPES=("${@:2}") || GROUPES=("lent piste vite virages rail" "freine bosses poudreuse saut chute" "sapin rocher piquet crescendo siege")
for g in "${GROUPES[@]}"; do timeout 200 "$GODOT" --headless --max-fps 60 --path "$JEU" -s "$T/son.gd" -- "$1" $g 2>&1 | grep -E "SON|SCRIPT" & done; wait

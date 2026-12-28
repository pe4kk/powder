#!/bin/bash
# construire.sh DOSSIER : fabrique le lanceur sous ses deux formes.
#   Powder.exe          un seul fichier, avec le logo ; inconnu de Windows
#   Powder-lanceur.zip  le programme officiel de Godot, intact, et Powder.pck : pour les PC où Windows refuse le premier
set -e
L=$(cd "$(dirname "$0")" && pwd); G=${GODOT:-godot}; mkdir -p "$1"; D=$(cd "$1" && pwd); V=$("$G" --version | grep -oE '^[0-9.]+\.stable'); T=$HOME/.local/share/godot/export_templates/$V/windows_release_x86_64.exe
"$G" --headless --path "$L" --import >/dev/null 2>&1 || true
"$G" --headless --path "$L" --export-release Windows "$D/Powder.exe" 2>&1 | grep ERROR || true
"$G" --headless --path "$L" --export-pack Windows "$D/Powder.pck" 2>&1 | grep ERROR || true
W=$(mktemp -d); mkdir "$W/Powder"; cp "$T" "$W/Powder/Powder.exe"; cp "$D/Powder.pck" "$W/Powder/"; rm -f "$D/Powder-lanceur.zip"; (cd "$W" && zip -qr "$D/Powder-lanceur.zip" Powder); rm -r "$W"; ls -la "$D"

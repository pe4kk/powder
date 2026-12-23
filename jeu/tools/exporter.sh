#!/bin/bash
# exporter.sh [dossier] : fabrique les versions Windows à envoyer à des amis (rien à installer), et une version Linux pour les essais.
#   Powder-windows.zip   : PC avec carte graphique
#   Powder-pc-leger.zip  : PC sans carte graphique ; même jeu, plus un override.cfg qui choisit le rendu simplifié (qualité Très légère au départ, voir menu.gd et aisance.gd)
# GODOT = chemin de Godot 4.5.1 ; les modèles d'export sont téléchargés au premier lancement (1,4 Go, dont on garde 160 Mo).
set -e
J=$(cd "$(dirname "$0")/.." && pwd); GODOT=${GODOT:-godot}; S=${1:-$J/../exports}; mkdir -p "$S"; S=$(cd "$S" && pwd)
V=$("$GODOT" --version | grep -oE '^[0-9.]+\.stable'); T=$HOME/.local/share/godot/export_templates/$V
if [ ! -f "$T/windows_release_x86_64.exe" ] || [ ! -f "$T/linux_release.x86_64" ]; then
  n=${V%.stable}; mkdir -p "$T"; curl -fsSL -o "$S/t.tpz" "https://github.com/godotengine/godot/releases/download/$n-stable/Godot_v$n-stable_export_templates.tpz"
  unzip -qoj "$S/t.tpz" templates/version.txt templates/windows_release_x86_64.exe templates/linux_release.x86_64 -d "$T"; rm "$S/t.tpz"
fi
rm -rf "$S/windows" "$S/linux" "$S"/Powder-*.zip; mkdir -p "$S/windows" "$S/linux"
"$GODOT" --headless --path "$J" --import >/dev/null 2>&1
for p in Windows:windows/Powder.exe Linux:linux/Powder.x86_64; do "$GODOT" --headless --path "$J" --export-release "${p%%:*}" "$S/${p#*:}" 2>&1 | grep -E "ERROR" || true; test -f "$S/${p#*:}"; done
cd "$S/windows"; zip -q -1 ../Powder-windows.zip Powder.exe Powder.pck
printf '; PC sans carte graphique : rendu simplifié. Supprimer ce fichier pour revenir au rendu complet.\n[rendering]\nrenderer/rendering_method="mobile"\nlights_and_shadows/directional_shadow/size=1024\nanti_aliasing/quality/msaa_3d=0\ntextures/default_filters/anisotropic_filtering_level=1\n' > override.cfg
zip -q -1 ../Powder-pc-leger.zip Powder.exe Powder.pck override.cfg; mv override.cfg "$S/override.cfg"
ls -la "$S"/*.zip

#!/bin/bash
# vues.sh sortie "nom:x,z,cap,ambiance,secondes,caméra[,mode[,vitesse[,nb,pas]]];…" : images de la vraie boucle du jeu, en Haute -> sortie_nom.jpg. RES=1280x720 pour les images finales ; METH="--rendering-method mobile" pour le rendu du PC sans carte.
# caméra : jeu fps loin contre dos cote face haut mains pieds oeil<hauteur> ; mode : virages droit chute saut salto arret. 2 à 4 minutes par lancement, un seul à la fois par machine : grouper les vues.
. "$(dirname "$0")/env.sh"; o=$1; shift; mkdir -p "$(dirname "$o")"
case "$* ${PLUS:-}" in *--palier=*) PAL=;; *) PAL=--palier=0;; esac      # sans carte graphique, « Rester fluide » se déclenche et réduit l'image : rayures et cristaux y sont flous et l'on juge à tort
XDG_DATA_HOME=${XDG_DATA_HOME:-$(mktemp -d)} timeout 1700 xvfb-run -a -s "-screen 0 ${RES:-960x540}x24" "$GODOT" --path "$JEU" --rendering-driver vulkan ${METH:-} --windowed --resolution ${RES:-960x540} --fixed-fps 30 -s "$JEU/tests/${SCRIPT:-vues}.gd" -- "$o" "$@" $PAL ${PLUS:-} > "$o.log" 2>&1; grep "^AB\|SCRIPT ERR\|SHADER ERR\|Killed" "$o.log"

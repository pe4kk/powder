#!/bin/bash
# v.sh préfixe scènes styles seulement LxH
S=/tmp/claude-0/s/465823952906/scratchpad; F=$(realpath $2); set -- "$1" "$F" "${@:3}"; cd $S/neige/jeu; R=${5:-960x600}
XDG_DATA_HOME=$S/neige/x_$1 VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json timeout ${T:-280} xvfb-run -a -s "-screen 0 ${R}x24" godot --path . --rendering-driver vulkan --windowed --resolution $R --fixed-fps 60 -s $S/neige/vue.gd -- $S/neige/o/$1 $2 $3 $4 2>&1 | grep "VUE\|GERBE\|SCRIPT\|SHADER\|ERROR" -A2 | grep -v "^--\|at: " | head -${N:-30}

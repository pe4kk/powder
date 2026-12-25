#!/usr/bin/env bash
# fetch_loin.sh DOSSIER : données du paysage lointain (tools/make_loin.py). IGN, Géoplateforme, licence ouverte.
#   pres_*  : 20,48 km autour du milieu de la zone skiable (2048, 2048), à 5 m ; loin_* : 81,92 km autour de l'origine, à 10 m
#   _mnt relief, _mnh hauteur des arbres (lidar) ou _mns surface, LANDCOVER.CLC18.png occupation du sol
set -eu; D=$1; mkdir -p "$D"; W="https://data.geopf.fr/wms-r?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&STYLES=&CRS=EPSG:2154"
prend(){ # couche nom x0 y0 x1 y1 format ; les coordonnées sont déjà en Lambert 93
  [ -s "$D/$2" ] || for e in 1 2 3; do curl -sf -m 180 "$W&LAYERS=$1&BBOX=$3,$4,$5,$6&WIDTH=2048&HEIGHT=2048&FORMAT=$7" -o "$D/$2.part" && mv "$D/$2.part" "$D/$2" && break || sleep 4; done; }
B="image/x-bil;bits=32"; E=ELEVATION.ELEVATIONGRIDCOVERAGE
for j in 0 1; do for i in 0 1; do      # pavés de 10 240 m
  x=$((996300-8192+i*10240)); y=$((6506100+8192-j*10240)); b="$x $((y-10240)) $((x+10240)) $y"
  prend $E.HIGHRES pres_mnt_$j$i.bil $b "$B"; prend $E.HIGHRES.MNS pres_mns_$j$i.bil $b "$B"; prend IGNF_LIDAR-HD_MNH_$E.LAMB93 pres_mnh_$j$i.bil $b "$B"
done; done
for j in 0 1 2 3; do for i in 0 1 2 3; do      # pavés de 20 480 m
  x=$((996300-40960+i*20480)); y=$((6506100+40960-j*20480)); b="$x $((y-20480)) $((x+20480)) $y"
  prend $E.HIGHRES loin_mnt_$j$i.bil $b "$B"; prend $E.HIGHRES.MNS loin_mns_$j$i.bil $b "$B"
done; done
[ -s "$D/LANDCOVER.CLC18.png" ] || curl -sf -m 180 "$W&LAYERS=LANDCOVER.CLC18&BBOX=955340,6465140,1037260,6547060&WIDTH=2048&HEIGHT=2048&FORMAT=image/png" -o "$D/LANDCOVER.CLC18.png"

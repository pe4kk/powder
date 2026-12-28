# Qualité « Ultra » : quoi améliorer (2026-12-28)

Tri de trois critiques (sous-agents) et de vraies photos (Poly Haven, CC0 : `snowy_forest_path_01`, `stierberg_sunrise` ; Wikimedia refuse nos demandes). Budget sur son gros PC : 90 images/s en QHD. Coûts jamais mesurés sur une vraie carte.
Essais dans `main.gd` `_ultra`, par `--ultra=ombres,arbres,teinte,rebond,air,bords`. Rien d'installé avant son avis sur images.

| Quoi | Où | État |
|---|---|---|
| Sapins de près : la neige est en grandes plaques ; en vrai, des paquets ronds et séparés | `make_arbres.py ultra`, `data/arbres_ultra.bin`, `arbre.gdshader` (matière 0,3) | en essai |
| Neige à l'ombre trop foncée et trop bleue (mesuré sur photo) | `teinte` | en essai |
| Ombres à la vraie taille du soleil | `ombres` | bon à l'image |
| Neige du pantalon en pois ronds : croûtes irrégulières (utile aussi en Haute, gratuit) | `givre.gdshaderinc` | à faire |
| Nuit : les lampes n'éclairent rien autour d'elles | `station.gd`, `decor.gd` | à faire |
| Poudreuse : vagues partout pareilles ; alterner lisse, rides, paquets | `cr_relief` | à faire |
| Gerbe : grains plus fins et plus denses, éclairés à contre-jour | `_make_jet`, `jet.gdshader`, `nuage.gdshader` | à faire |
| Paquets de neige qui tombent des arbres (le son existe déjà, rien ne se voit) | signal `neige_tombe` d'`ambiances.gd` | à faire |
| Petits rochers en pyramides, parois en lames pointues | `rocks.gd`, `make_roches.py`, `make_bords_parois.py` | à faire |
| Mélèzes trop orangés et sans neige ; pied des troncs trop lisse (en vrai, la neige y remonte) | `make_arbres.py`, `terrain.gdshader` | à faire |
| Damage trop régulier ; autres skieurs sans plis ; toits et murs des villages ; fond de vallée plat ; buée trop grosse à l'arrêt | voir critiques | plus tard |

Écarté : lumière qui rebondit (SSIL/SSAO), presque invisible et chère.

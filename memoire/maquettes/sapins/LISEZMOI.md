# Maquette « sapins réalistes et lumière » (2026-12-25)
Hors du jeu. Rameaux scannés Poly Haven `fir_tree_01` (CC0), textures 2k `twig_*` et `bark_diff` à mettre dans `src/fir/`.
1. `branche.py` : compose quatre branches entières (couleur, relief, neige). 2. `arbres.py` : quatre sapins de 5 700 à 6 200 triangles sur cartes pliées (`arbres.bin`).
3. `sapin_vrai.gdshader` : aiguilles, neige, lumière. 4. `arbre.gd` : arbres seuls, en 15 s ; `maq.gd` : avant / maquette au même endroit (`lumiere()` = les nouvelles couleurs). Les chemins en tête des scripts sont ceux de la session.
Reste pour le jeu : pin cembro et mélèze dans ce style, sapins au-delà de 130 m, passage de l'un à l'autre, rendu simplifié inchangé, coût.
Coût (rendu logiciel, 1280x720, lisière en -1486,4454, une seule mesure, machine occupée) : jeu actuel 1 340 à 1 580 ms ; maquette telle quelle 7 870 ms ; version `--eco` 2 170 ms, environ + 37 %, image presque pareille : seuls les arbres vus sont dessinés, modèle moyen (`arbres.py moyen`, 1 900 triangles) au-delà de 38 m, ombres portées par les modèles actuels. Pas mesuré sur une vraie carte.

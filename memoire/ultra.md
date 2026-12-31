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

**Son avis (2026-12-28)** sur le premier essai (paquets de neige seuls) : « c'est mieux mais je ne vois pas trop de différence ». Règle : Ultra doit se voir au premier coup d'œil ; juger chaque essai à côté d'une vraie photo.
**Deuxième essai** (`--ultra=ombres,arbres,teinte,oeil`), envoyé avec la photo : ombre claire (`ombre_claire`, lumière ambiante), œil qui s'habitue en forêt (`_habitue`), neige sur les troncs et à leur pied (`pied`).
Restes vus à l'image : bord net de la neige au pied du tronc sur la pente ; plaque grise plate tout près du skieur (branche basse) ; paquets trop gros et trop lisses, à casser en plus petits ; ombres des branches lointaines encore anguleuses ; neige au soleil un peu jaune à côté de la photo. Coût sur une vraie carte : pas mesuré.

**Vraies photos de ski** (demandé le 2026-12-28 : « cherche des images au ski, pas juste dans la neige ») : Open Images (classe « Ski », `/m/071p9`), listes sur `storage.googleapis.com/openimages/v5/`, images sur `open-images-dataset.s3.amazonaws.com/validation|test/ID.jpg`. Jamais dans le dépôt.
Mesures sur ces photos (0 à 255) : poudreuse au soleil 206/210/215 à 230/237/241 ; ombre à côté du soleil 158/174/193 à 181/198/216 ; **tout à l'ombre 180/204/248 à 200/215/244**, très clair et bleu. Le jeu en Haute, à l'ombre : 98/118/152.
Règle de l'utilisateur : la clarté dépend de l'ombre ou du soleil. `_habitue` (main.gd) regarde donc la part de neige à l'ombre devant la caméra (montagne et arbres).

**Poudreuse** (sa règle : brassée si des gens sont passés, lisse sinon) : `sol` = `data/brasse.png` (`tools/make_brasse.py data`) et `cr_brasse` ; environ 10 % du hors-piste brassé, 85 % vierge. **Gerbe** : `gerbe` = nuage plus blanc et plus plein (`blanc`), présent aussi tout droit (`_panache`).
Essai complet : `--ultra=ombres,arbres,teinte,oeil,sol,gerbe`. Vues qui servent : brassée `-1376,1928,-1.49`, virage `-780,2920,-2.16`, forêt vierge `154,-1345,0`.
Reste : la gerbe un peu rugueuse, à adoucir ; tout droit en forêt elle se voit à peine ; pied des troncs ; ombres anguleuses ; neige du pantalon ; nuit ; paquets qui tombent ; rochers.

**Son avis (2026-12-28) sur la poudreuse brassée et la gerbe** : « y'a pas ou peu de différence, si ? ». Constat : vrai sur ces deux vues, seul le grain du sol change ; ciel, montagnes, arbres et lumière y sont identiques. Le gain net est en forêt. Ne plus empiler de petits détails : viser ce qui change toute l'image (vrai relief de la neige avec ses ombres, lumière, grande gerbe).

**Troisième essai (2026-12-28 au soir), visible au premier coup d'œil** : lumière (`lumiere` : air limpide, ciel profond, contraste), neige brassée qui porte sa propre ombre (`cr_haut`, `cr_brasse`), grande gerbe (420 bouffées). « Ultra » est branchée dans Réglages → Qualité (cinquième choix, `opts.quality` = 3, jamais d'office), réglages dans `ULTRA` (`main.gd`). `menu`, `etats`, `souple` : 0 défaut.
Sa demande : pousser le réalisme jusqu'à 93 % de sa limite hebdo (91 % affichés chez lui à 18 h 30), puis s'arrêter.
**Avant de livrer** : taches grises isolées dans la neige brassée (vue `-780,2920`, en bas à droite), cause pas trouvée ; regarder forêt et poudreuse avec `lumiere` et `ombres` ensemble, crépuscule et nuit ; passage Ultra → Haute → Ultra ; `masquage`, `melange` (y ajouter la qualité 3) ; coût sur une vraie carte ; puis VERSION 0.2.0, journal, `main`, `en_ligne.sh`.

**Accord donné le 2026-12-28 au soir** : une fois les trois points réglés (taches grises ; forêt, soir et nuit ; passage Ultra → Haute en pleine partie), mettre Ultra sur `main` et en ligne en **0.2.0**, sans redemander.

**Son avis (2026-12-28 au soir) sur la neige brassée du troisième essai** : « on dirait que le relief est comme si elle était lisse ». À faire avant la livraison : (1) de vrais volumes près du skieur, en ajoutant `cr_haut` aux sommets du carré de neige fine (`vive_h`, mailles de 12 cm), effacé au bord du carré ; (2) des mottes et des paquets cassés aux bords francs au lieu de longues courbes molles (`cr_haut` : sillons plus courts, interrompus, débris de 5 à 30 cm) ; juger en vue rasante, à côté de la photo de ski.

**Corrigé juste après** : `cr_haut` refaite (paquets et mottes aux bords cassés, sillons interrompus) et ajoutée aux sommets du carré de neige fine : vrai volume à 5 m autour du skieur. Les taches grises isolées ont disparu avec. Reste à voir : un peu « papier froissé » de tout près, il manque du grain entre les plis ; les skis s'enfoncent-ils bien dans les paquets (image de près, chute) ?

## Aspire 14 AI (puce Adreno X1-45, 1920×1200), test détaillé en Haute du 2026-12-28 au soir

Image entière : forêt 54 ms, poudreuse 58 ms (19 à 27 images/s avec la 3D à 52 %, « Rester fluide » déjà au plus bas). Gain sans chaque partie, forêt | poudreuse : contours 2X 6 | 8, contours sans 14 | 16 ; toutes les ombres 14 | 10 (sapins 6) ; neige qui se creuse 8 | 8,5 (même en forêt : suspect) ; sol 5 | 9 ; rochers et parois 4 | 9 ; neige détaillée 0 | 5 ; village 2 | 4 ; sapins 2 | 4. Passer la 3D à 70 % coûte 17 ms. But : 25 ms. À remesurer après la 0.2.1, qui ne dessine plus la forme à part sur cette puce.

## Photos des Arcs prises par l'utilisateur (2026-12-29, 15 photos, grand beau, peu de neige)

Jamais dans le dépôt (des gens y sont reconnaissables). À exploiter seulement quand il le dira : il n'avait plus de limite ce jour-là. Gardées dans la page privée « Powder : photos de référence » de son compte.

- **Neige au soleil** : gris clair, pas blanc pur ; à l'ombre, bleu franc et soutenu. Limite d'ombre nette, longues ombres d'arbres qui épousent les creux.
- **Piste** : damage à peine visible par endroits ; surtout des rayures fines dans tous les sens près des remontées et des croisements, des grains et petites boules, des plaques lisses entre. Plus chargé que la règle actuelle (« peu de traces, damage visible d'abord ») : lui demander avant de changer.
- **Poudreuse** : très lisse, grain fin, rides de vent en plumes par endroits. Trace : deux sillons nets, bords en miettes plus blancs que la neige autour. Bord de piste : bourrelet de mottes.
- **Arbres** : sans neige ces jours-là. Épicéas vert olive sombre, mélèzes nus bruns et dorés, très nombreux, fins rameaux tombants, troncs à écorce rousse et crevassée, lichen ; creux au pied. Le jeu les montre enneigés : choix à lui demander.
- **Roche** : brune à gris-brun, en bancs inclinés, neige posée en bandes sur les replats ; éboulis de petits cailloux dessous ; herbe rousse qui perce sur les bosses soufflées. Aiguille calcaire claire au-dessus de Fond Blanc.
- **Ciel** : bleu profond, presque marine en haut, clair à l'horizon, sans nuage ; lune de jour. Fond de vallée brun, sans neige.
- **Objets** : canons à neige (perche claire inclinée, socle rouge rembourré), filets rouges, jalons, disque de piste (nom en arc, numéro au centre, secteur dessous : Comborcière 4 Arc 1600, Refuge 7 Arc 2000, Fond Blanc 8 Arc 1600), poteau de bois à flèches, gare en dôme gris et portique « Marmottes 32 ».

## 2026-12-31 : sapins, mottes, ombres

Fait : sapins refaits, neige brassée en mottes, ombres sans formes anguleuses, gerbe bleutée (détail dans le journal). À l'œil, reste : sous-bois trop uniformément à l'ombre (moins de taches de soleil qu'avant), pins cembro en masses sombres, neige brassée moins visible de loin, mesure sur une vraie RTX 4060 Ti 8 Go (but 90 images/s).

**Troisième essai du 2026-12-31** (branche `claude/project-thread-gzq5xv`) : `t_aig` (aiguilles, près de 15 m) et `t_grain` (grain de la neige, près de 26 m) lus en Ultra seulement ; `aiguilles.png` et `grain.png` par `tools/make_aiguilles.py` et `tools/make_grain.py`, puis import. Grain : garder peu de grosses bosses dans la tuile, sinon la neige à l'ombre se couvre de taches bleues. Ciel : ne pas l'éclaircir, à côté de la version en ligne il paraît terne. Reste : mesure sur sa RTX 4060 Ti (but 90 images/s), rameaux des mélèzes un peu en masse, pins sombres.

**Quatrième essai du 2026-12-31** (branche `claude/project-thread-gzq5xv`, installé avec son accord dans la 0.5.1), pour « un rendu splendide, comme dans la vraie vie » :
- ombres nettes (`light_angular_distance` à 0, `shadow_blur` 0,6) : elles reprennent la forme des sapins ; le soleil large les effaçait presque ;
- ciel : `pur` dans `sky.gdshader`, un seul dégradé jusqu'à l'horizon, plus de bande blanche ;
- `creux` dans `ULTRA` : pénombre sous les branches ; calculée à l'écran dans la 0.5.1 (bande sombre en haut de l'image sur pente très raide), remplacée au cinquième essai ;
- neige des branches en paquets de 30 cm (`bp` dans `arbre.gdshader`), aiguilles plus vertes ; plus de monticule au pied, le tronc est planté plus bas (−0,75 m) ;
- à l'ombre, moins bleu (photos : bleu/rouge 1,3, vert/rouge 1,14) ; traces sur piste moins bleues (`bleu` dans `tracks.gdshader`) ; ondulations de 1 à 3 m hors-piste.
Peinture en rendu logiciel, contre la 0.5.0 : piste + 1 à 3 %, forêt + 10 % environ, surtout `creux`. Jugé à l'aveugle par un agent neuf (avant les dernières retouches) : préféré sur 8 vues sur 8, dont 5 nettement. Restes : neige des pins cembro encore plate de tout près.

**Cinquième essai du 2026-12-31** (sur la branche ; à montrer avant d'installer) :
- pénombre sous les arbres et les gros rochers calculée d'avance : `ombrage.png` par `tools/make_ombrage.py data`, puis import (à refaire si `forest.f32` ou `rocks.f32` changent). Plus de SSAO : ni bande ni taches, et moins cher ;
- neige des gros rochers : le modèle penche avec la pente, son manteau finissait en plaque blanche ou en « ballon » sur des faces trop raides. `Rocks._manteau` le découpe et l'arrondit (CUSTOM0 : dehors et distance au bord), `rocher.gdshader` le troue là où la neige ne tiendrait pas (`tient`) et évase son pied dans la pente ; `ro_neige` suit les mêmes règles d'ombre et de grain que le sol. Essayé et retiré : peindre de la pierre sur le manteau (des « boudins »). Affichage seulement : sur ces faces raides, on touche encore l'ancien manteau, jusqu'à 40 cm avant la roche qu'on voit.
Peinture en rendu logiciel, contre la 0.5.1 : piste - 17 %, forêt - 14 %, haute montagne - 14 à 19 %. Un point blanc de deux pixels vu ici en 1600×900 : positions invalides envoyées par le rendu logiciel, pas le jeu.

## Rochers et cailloux (2026-12-31, installés avec son accord)

D'après sa photo dans le vent ; partie `roche` de `ULTRA`.
- `feuillets.gdshaderinc` : bancs de schiste calculés dans le monde (quatre épaisseurs), neige sur les marches, teintes grises, vertes, rouille ; `fe_avance` fait avancer les bancs pour de vrai de près (`Rocks._finement`). Collisions inchangées.
- `cailloux.gd`, `herbe.gdshader` : cailloux de moins de 20 cm de rayon et herbe givrée, affichage seulement, à plus de 8 m des pistes. Sa règle : **petits, nombreux sur les falaises et pentes très raides (plein au-delà de 42 degrés), très rares sur le hors-piste peu pentu (presque rien sous 33), aucun sur les pistes** (`Cailloux.dose`).
- Neige déchirée au bord des massifs : la neige déborde sur la pierre proche du manteau (`_poudre`, COLOR.a) et sur la roche à fleur de pente (`suit` dans `rocher.gdshader`). Bien moins visible, pas entièrement disparue.
- Essayé et corrigé : couleurs trop vives, cassures d'aplomb (on voyait un mur de briques).
- Reste : grandes faces lisses vues à 2 m ; coût sur une vraie carte.

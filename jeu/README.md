# Powder (ski aux Arcs, Godot)

Ski libre et slalom chronométré aux **Arcs** (Arc 1600, 1800, 1950, 2000, Villaroger, Peisey-Vallandry et l'Aiguille Rouge à 3 226 m ; 10 × 10 km) : vrai relief IGN taillé en facettes, pistes, remontées et bâtiments aux
positions réelles, 116 000 sapins relevés un par un, montagnes jusqu'au Mont Blanc. Le relief affiché est aussi celui de la physique.

## Lancer le jeu sur ton PC

1. Télécharge **Godot 4.5.1 ou plus récent** (version standard, pas « .NET ») : https://godotengine.org/download/archive/4.5.1-stable/
   C'est un seul fichier à dézipper, aucune installation.
2. Récupère le dépôt `powder` : GitHub Desktop → **File → Clone repository**, ou sur GitHub **Code → Download ZIP**, puis dézippe.
3. Lance Godot → **Importer** → choisis `jeu/project.godot` → **Importer et modifier**.
   La première ouverture importe les fichiers (1 minute).
4. Appuie sur **F5** (ou le bouton ▶ en haut à droite) pour jouer.

Place nécessaire : environ 1 Go (Godot + projet + fichiers importés).

## Ambiances

Menu → Réglages → Lumière : **Grand bleu**, **Heure dorée** (par défaut), **Crépuscule** ou **Mer de nuages**.

Réglages de lumière : `scripts/mood.gd` (`M` : valeurs de départ des quatre ambiances ; `vraie` : ce que la Haute en fait, à toucher en premier). Ce qui la compose en Haute :
- lumière d'ambiance tirée du ciel peint, donc orientée : bleue par-dessus, claire par-dessous, où la neige renvoie le soleil (`sol` dans `sky.gdshader`) ;
- air (`air.gdshaderinc`, commun à tout le décor et à toutes les qualités) : plus dense dans la vallée, plus lumineux du côté du soleil ;
- arbres à contre-jour (`arbre_lumiere` dans `arbre.gdshaderinc`) : les bouts de branches s'allument, le cœur reste sombre ;
- liseré du skieur (`lisere.gdshaderinc`, force réglée par `main.gd:_shade` : éteint à l'ombre d'une montagne ou d'un arbre) ;
- ombre plus profonde sous les arbres (`v_couvert` dans `terrain.gdshader`). Le relief ne projette son ombre en direct que sur les deux anneaux proches : au-delà, `sun_core.png` la contient déjà.

Rayons de soleil (`rayons.gd`, Moyenne et Haute ; couleur par ambiance : `Mood.RAYON`) : calculés sur l'image, à contre-jour seulement. `FORCE` les règle tous ; Légère et Très légère n'ont pas d'effet de caméra du tout. Pas d'accents dans les fichiers `.glsl` : l'import de Godot s'en plaint.

Menu → Réglages → Sapins : six choix (« Variés » par défaut : quatre espèces mélangées).

## Commandes

| Action | Clavier / souris | Manette |
|---|---|---|
| Tourner | ← → (ou Q, D) | stick gauche |
| Schuss / pousser sur les bâtons | ↑ (ou Z) | gâchette droite |
| Freiner (chasse-neige) | ↓ (ou S) | gâchette gauche ou B |
| Sauter (maintenir puis relâcher) | Espace | A |
| Recommencer d'en haut (dernier départ choisi) | R | X |
| Revenir sur la piste | T | LB |
| Caméra (proche, large, première personne) | C | Y |
| Regarder autour | bouger la souris, sans clic (Réglages → Souris) ; la caméra revient seule derrière | stick droit |
| Revoir son dernier saut | B (Espace ralenti, C autre vue, B ou Échap revenir) | croix haut |
| Regarder un ami skier | F (← → un autre ami, C la vue, Échap revenir) | |
| Zoom | molette | |
| Plan des pistes (clic n'importe où : partir de là) | M | Select |
| Prendre la remontée (au pied) | E | RB |
| Descendre d'un télésiège | Espace | A |
| Couper / remettre le son | N | |
| Plein écran / fenêtre | F11 | |
| Menu | Échap | Start |
| Dans les réglages et le carnet : onglet suivant | Tab (Maj + Tab : précédent) | RB (LB) |

En l'air : ← → pour tourner, ↑ salto avant, ↓ salto arrière, Espace ou V pour un grab (chaque nouvel appui en change). La rotation dépend de l'élan : à l'arrêt, un petit 180 au plus ;
un 360 demande environ 30 km/h et un saut préparé ; un salto demande un tremplin, une bosse, une rupture de pente, ou une vraie pente à bonne vitesse.

**Se poser** : sur la neige, aucune hauteur n'est perdue d'avance. Plus la chute est haute et le sol plat, plus il faut être droit (salto fini) et dans l'axe (skis dans le sens où l'on va) : environ 48° d'écart permis pour 11 m, 32° pour 20 m, 22° pour 32 m (`DROIT` et `AXE`, `skier.gd`), et l'on y laisse jusqu'à la moitié de son élan. Le message de chute dit ce qui manquait. La roche ne pardonne que 5 m. Touches lâchées en l'air, il finit seul sa rotation, mais plus doucement sur un vrai saut que sur un petit (`_aide`) : lâcher n'importe quand ne suffit pas. Contrôles : `tests/banc.sh plat`, `tests/banc.sh brouillon` (joueur soigné, joueur qui appuie au hasard).

**Revoir son saut** (`rejeu.gd`) : les vingt dernières secondes sont gardées en permanence, B les rejoue avec un second corps ; le nôtre ne bouge pas. Contrôle : `DUREE=400 tests/banc.sh rejeu [corps|camera]`.

**En arrière**, l'allure plafonne 15 % plus bas qu'à l'endroit (`ARRIERE`).

**Enchaîner** : Espace appuyé juste avant de se poser (moins d'une demi-seconde) prépare déjà le saut suivant. ↓ ou ↑ gardée enchaîne les saltos s'il reste assez de hauteur ; le jeu n'arrête plus la rotation à la place du joueur : c'est à lui de lâcher à temps (seule aide : un premier salto déjà debout juste avant le sol se pose). Un double salto (ou un cork de plus d'un tour) garde un reste de rotation : lâché tôt, il arrive debout en douceur ; lâché tard, il bascule trop loin, et la touche inverse le redresse. Une touche de salto donnée sans assez d'air : il se groupe un instant, puis y renonce.

**Freiner en tournant** : ↓ et une flèche ensemble serrent le virage en dérapant, de quoi contourner un obstacle ; tenues longtemps, elles arrêtent.

**Skier en arrière** : un 180 (petit saut et flèche) laisse le skieur dos à la pente. On tourne, freine et saute comme d'habitude, sans schuss complet.
Un nouveau 180 le remet face à la pente ; presque à l'arrêt, ↑ suffit. Les figures lancées en arrière s'appellent « Switch… » et rapportent un peu plus.

**Bosses** : tout schuss, on est secoué, freiné, puis on tombe. Seul un vrai choc secoue (la bosse qui monte d'un coup sous les skis, `AVALE` et `_secoue` dans `skier.gd`), jamais une touche ; gauche et droite tapotées sans tourner ne comptent pas. Enchaîner les virages en cadence (un changement de côté toutes les 0,5 à 2 s) rend l'équilibre et relance un peu.

## Explorer

- **120 étoiles** à ramasser (20 par secteur), au-dessus d'un saut ou dans un couloir (`tools/eclaircit_etoiles.py`). Pas de collection de lieux : ils sont tous nommés sur le plan ; refuges, igloos et animaux se croisent, rien ne les compte.
- Menu → **Carnet** : les étoiles par secteur. Les 22 premières **tenues** et les 10 premiers **skis** sont libres ; les suivants se gagnent avec une énorme figure (`Monde.WEAR`, quatrième valeur ; `Skis.FIGURES`), sans fin pour les skis. Contrôle : `tests/banc.sh recompenses`.
- Réglages → **Casque** : 15 choix, six formes (`scripts/casques.gd`, une ligne par casque : forme, couleurs, motif, mat ou brillant ; dessin : `shaders/casque.gdshader`). Accroché à l'os de la tête, visible chez les amis.
  Contrôle : `tests/banc.sh casques`. Une image d'essai : `--casque=5`.
- Réglages → **Sac à dos** (Oui/Non) et **Masque** (Or, Argent, Bleu glacier, Noir, et cinq autres à gagner).
- Au pied d'une remontée, **E** (manette : RB) t'emmène en haut.
- **8 itinéraires hors-piste** chronométrés, balisés de fanions orange (verts pour les deux en forêt) : Face est de l'Aiguille Rouge, Grand Col – La Gurraz, Combe du Mont de la Gurraz, Glacier de Turia, Col d'Entreporte, Combe des Frettes, Bois de Planchamp, Forêt de Pierre Grosse.
- **Chemin des itinéraires** : deux bords colorés posés sur la neige, l'espace entre eux à peine éclairé, montrent le passage, vert en forêt (Forêt 1 à 44, Bois de Planchamp, Forêt de Pierre Grosse), orange en haute montagne ; il s'allume à moins de 85 m d'un tracé,
  jamais sur une piste. Réglages → « Chemin des itinéraires » : Film, Bords (au départ), Vagues, Non (`--voie=0` à `3`). Code : `scripts/voie.gd` (couleurs `VERT` et `ORANGE`, portée dans `regle`), dessin : `shaders/voie.gdshader`.
  Contrôle : `tests/banc.sh voie` (collé au relief, sans trou, absent des pistes).

## Figures, points et rangs

Menu → Carnet → **Figures** : 115 figures à réussir, en huit familles (rotations, saltos, corks, grabs, en arrière, rails et box, Misty et Rodeo, Rewind et Late) et cinq difficultés, avec ton meilleur score et
le nombre de fois. Du 180 au **2880**, jusqu'à l'**Octuple Cork**, et sans fin : passé le dernier, le carnet ouvre toujours le suivant (Nonuple Cork, 3060, Sextuple backflip… ; `SUITES` et `liste()` dans `figures.gd`, noms par `Skier.fois`). Contrôle : `sans_fin`. Une nouvelle s'annonce d'une ligne en haut de l'écran.
**Misty** : salto avant et vrille ensemble. **Rodeo** : salto arrière d'abord, la vrille lancée la tête en bas (sinon, c'est un Cork). **Rewind** : tourner d'un côté, puis de l'autre. **Late** : ne rien faire pendant la première moitié du saut. **V** : quatre autres grabs (Japan, Nose, Blunt, Octograb). Preuve que chacune est possible : `figures_dures`, `figures_neuves`, `figures_rails` et `figures_geantes` (`tests/`). Posés par le robot : cinq et six saltos sans élan, sept à partir de + 90 %, huit de + 120 %, neuf de + 190 %.

- **De la vitesse en plus** : chaque figure posée fait aller un peu plus vite pendant 20 s, partout, course ou non : 360 → 1,4 %, Backflip → 2 %, 720 → 2,7 %, Double Cork 720 → 5,8 %, Triple Cork 1080 → 8,6 % (`Skier.part`),
  multiplié par 1 (posé de justesse) à 1,5 (parfaitement dans l'axe). Un petit saut donne moins, la même figure refaite dans la minute deux puis trois fois moins. Les bonus s'ajoutent sans limite, et chacun garde son propre compte à rebours ; plus de vitesse donne plus de hauteur sur un tremplin, et l'impulsion des jambes monte des deux tiers (+ 30 % d'élan, + 20 % d'impulsion) ; une chute efface tout. Le nom de la figure
  affiche le gain. Contrôle : `tests/banc.sh gain`.
**Jauge « Élan »** (en haut à droite, `jauge.gd`) : la barre est la vitesse gagnée (pleine à 30 %, le chiffre continue de monter), un morceau par figure ; le trait fin sous chacun est son temps qui reste ; il bat ses trois dernières secondes, puis s'en va. **Fête** : sept niveaux selon la difficulté (`Figures.PALIERS`, `TEINTES`), du blanc muet d'un 180 au nom rose et or d'un Triple Cork, puis « légendaire » (Quad Cork 1800, 2880 avec un grab) aux couleurs d'aurore boréale ; accords `sounds/bravo_1..5.wav` faits par `tools/make_bravo.py`. Contrôle : `tests/banc.sh fete`.
- **Tourner plus vite** : après un tour et demi, ou après un premier salto, tenir un grab (Espace) accélère peu à peu la rotation. Il faut lâcher à temps pour se poser dans l'axe.
- Salto et vrille ensemble (cork) tournent 15 % moins vite qu'une vrille ou un salto seul (`CORK`, dans `skier.gd`).
- Les rotations au-delà de 1440 et les triples corks demandent une falaise ou une rupture de pente, en hors-piste.
- Un demi-tour subi, une vrille posée à moitié ou un saut sur place ne comptent pas.

**Exploits** (même carnet, page à part) : 28 défis qui ne sont pas des figures, chacun avec sa règle chiffrée : longueur et temps des sauts, sapins frôlés, virages dans les bosses, modules du snowpark, toits, câbles, sièges.
12 et 25 réussites (figures et exploits ensemble) débloquent les masques « Aurore » et « Magma ». Les anciennes sauvegardes se relisent entières.

Une figure n'entre dans la liste (`LIST`, dans `scripts/figures.gd`) que si un robot l'a posée : `DUREE=1500 tests/banc.sh figures_dures i/6` (`--extremes` : seulement les plus dures, environ 10 min ; `--clefs=2160,qcork1800` pour n'afficher que celles-là).

Les points (figures, rails, sapins frôlés, étoiles) sont gardés d'une partie à l'autre et font monter de rang, de **Débutant** à **Légende des Arcs** (2,5 millions), puis dix rangs de plus jusqu'à **Mythe des neiges** (100 millions) ; certains rangs débloquent un masque
(`RANKS`, dans `scripts/figures.gd`). Répéter la même figure, ou sauter sur place, rapporte de moins en moins. Contrôle : `tests/banc.sh collection`.

## Plan

**M**, puis molette (ou + et −, ou les gâchettes). Le plan se précise en trois temps : les secteurs, les grandes pistes, puis tous les noms, écrits le long des tracés. Tout près, les flèches donnent le sens
de la descente. Passer la souris sur une piste l'allume d'un bout à l'autre et donne son nom, sa couleur et sa longueur. « TS », « TC », « TPH », « TK » : télésiège, télécabine, téléphérique, téléski.
Le fond est `data/map.jpg` (`tools/make_map.py`) ; pistes et noms sont placés par `scripts/plan.gd`. Contrôles : `tests/banc.sh plan` (chevauchements, noms ambigus), `tests/banc.sh carte` (temps par image quand on glisse, survole ou zoome).

## Snowpark

À sa vraie place, au téléski Snow Park (Arc 1800) : plan (**M**), puis clic sur le rond blanc « Snow Park » ou n'importe où sur la ligne violette.
Trois lignes côte à côte : **bleue** à droite (sauts de 11 à 13 m, box), **rouge** au milieu (15 à 17 m), **noire** à gauche (19 à 21 m, longs rails).
Deux plongeons raides donnent l'élan, avant les premiers sauts et après les rails. Arrivée aux premiers sauts : environ 53 km/h sans rien faire, 62 à 70 en tenant ↑ (sur la noire, tenir ↑ est nécessaire pour passer les plats).

- **Six arrêts par ligne** (2027-01-01) : un saut, deux modules, une seule rangée de rails, deux sauts ; au moins 30 m de neige libre entre deux, pour se poser, souffler et viser. `make_parc.py` refuse une disposition plus serrée (`ESPACE`). Les rails sont deux par ligne, côte à côte : le plus simple dans l'axe, le plus dur 8 m à sa droite ; ils finissent au bord du plongeon, pour un salto en sortant.
- **Entre les premiers sauts et les rails** : à droite des rouleaux puis la baleine (un gros dos rond) ; au milieu le hip (réception tournée sur le côté droit) puis le dôme (box large et bombé) ; à gauche le step-up (on atterrit plus haut) puis la spine (une arête, on retombe d'un côté ou de l'autre).
- **Sauter plus haut** : maintenir Espace dans l'élan, relâcher sur la bande de couleur. En l'air, les figures habituelles.
- **Rails et box** : viser l'élan, le skieur se pose tout seul. ← → : skis en travers ; changer de côté : swap ; Espace : sauter du rail. Au bout, il se remet droit. Sur les rails et, plus doucement, sur les box, le corps part peu à peu d'un côté : de petits appuis ← → le redressent, sinon il glisse à côté et la figure est perdue.
- **Toits** : un saut depuis un talus ou un bord de piste mène sur bien des chalets ; on glisse sur la neige du toit et on ressort par le bord. Arrivé un peu court (moins d'un mètre sous le bord), le skieur se hisse. Les cheminées sont dures.
- **Câbles, sièges et cabines** : un câble se prend comme un rail, dans le sens de la descente ; Espace saute, les pylônes se passent tout seuls, et l'on est ralenti puis lâché avant la gare du bas. Un siège ou une cabine qui descend porte le skieur jusqu'à ce qu'il saute.
  Exploits : « Toit », « Toit à toit », « Gare », « Câble », « Siège », « Cabine ». Contrôles : `DUREE=600 tests/banc.sh toits` (posé, glissé, sorti, tombé) et `tests/toits_cherche.gd` (ce qui est vraiment atteignable, plusieurs minutes).
- **Télésièges** : on s'assoit sur un siège qui monte. Le plus simple : grimper sur le **quai de neige** de la gare du bas, s'arrêter sur la ligne rouge face à la montée, le siège suivant cueille le skieur (un toutes les 5 s).
  On peut aussi sauter dessus en route. Il faut être à peu près en face d'une place libre et ne pas arriver trop vite ; sinon le siège passe, sans chute. **Espace** pour descendre quand on veut ; en haut, le skieur se lève et repart tout seul.
  Réglages : `PRISE` et `_assoir` (`skier.gd`), quais : `_quai` (`station.gd`, `QUAIS := false` les retire). Contrôle : `DUREE=900 tests/banc.sh telesiege [quai|prise|montee|saut]` ; images : `tests/telesiege_img.gd`.
  **À plusieurs**, on peut monter côte à côte sur le même siège : les sièges de tous marchent à l'heure de celui qui invite (`TOP`/`TOC` dans `reseau.gd`, rattrapage de 10 % au plus dans `Station._accorde`), un siège sur deux part vide, une place prise ne l'est qu'une fois. L'ami assis est posé sur notre siège, pas là où le réseau le dit. Contrôle : `DUREE=500 tests/banc.sh siege_deux`.
- Les points de tout le passage s'additionnent, avec un record.
- **Ralenti** léger sur les grosses figures (salto, plus d'un tour, ou presque un tour avec un grab), seulement au snowpark. Réglages → « Ralenti au snowpark ».

## Hors-piste

Près de 1000 sauts naturels (deux petits fanions orange à la lèvre), dans les couloirs en forêt et sur les pentes vierges (`tools/make_jumps.py`), et plus de 200 petits tremplins et des séries d'ondulations sur les pistes qui n'en avaient pas.
Frôler trois sapins ou plus à la suite rapporte des points de style. Le Carnet montre tes points, tes médailles et tes exploits.

## Chrono

Chaque piste a une fine ligne verte peinte en haut. Le damier, les fanions et le panneau d'arrivée n'apparaissent que pour la piste dont le chrono tourne. Le chrono part et s'arrête tout seul ; le panneau en haut à
droite dit quelle piste est chronométrée, avec le record. Le jeu ne se met jamais en pause. Quitter la piste arrête le chrono.
Les 44 couloirs en forêt sont chronométrés aussi (fanions verts). Bronze, argent ou or par parcours, fantôme bleu de ton
record et fantôme à la couleur de la prochaine médaille. Une chute ajoute 3 s. R pendant la course ou juste après l'arrivée pour recommencer. Sur le plan (M), les losanges montrent les pistes
chronométrées, ton record et le temps à battre. Médailles : `tools/make_medals.py`
(l'or demande de faire mieux que deux robots, qui ne font pas de figures ; marche à suivre en tête du fichier ; compter 3 à 5 min par quart pour le robot rapide,
environ 10 min par quart pour l'« humain », estimé sur dix pistes) ; défauts à ne pas revoir : `tests/defauts.gd`.
Snowpark : `tests/banc.sh parc_fou [i/3] [--quoi=relief,hasard]` (relief affiché contre relief touché, puis skieurs lancés de tous les côtés sur chaque module) ; `apres_chute` (rien ne reste d'un saut interrompu).
Au pire moment : `amis_etats` (regarder un ami depuis l'accueil, un slalom, une chute, un siège, un câble) ; `brutal graine [images] [--ou=gares,village,parc,bosses,bord,cables,sieges,rochers,foret] [--libre]` (touches et interruptions au hasard ; surveille à chaque image le skieur et la caméra) ; `yeux` (première personne pendant les chutes, jamais sous la neige) ; `gares` (`DUREE=500` : pieds, socles et barrières touchent la neige, sièges qui passent sans rien toucher, skieurs lancés de partout).
Collisions : `DUREE=200 tests/banc.sh envol [i/n] [--pres=x,z,rayon] [--graine=1] [--duree=60]` (skieurs lancés contre les bâtiments et les gares ; signale vitesses, hauteurs et positions impossibles).
Traces : `tests/banc.sh memoire` (traces gardées d'une partie à l'autre, relues, triées ; avec `-- --relais=ws://127.0.0.1:8787`, partagées par un relais d'essai) ; figures sur câble, siège ou rail : `figures_cables` ; corps qui tombe : `articulations`.
Chutes et corps : `tests/banc.sh chutes [i/n] [--sorte=blocs,murs,…] [--espace]` (chutes contre chaque sorte d'obstacle, relevé compris), `cailloux` (Espace martelé dans les rochers), `DUREE=400 tests/banc.sh corps [--filtre=grab] [--planche=/tmp/p.var]` (toutes les poses et leurs passages : membres trop pliés, bâtons dans la neige, à-coups), puis `. tests/env.sh; ecran -s $T/planche.gd -- /tmp/p.var /tmp/p.png "grab Mute 1.2|schuss 1.2"` (les mêmes poses en images, de trois côtés).

Glisse : `tests/banc.sh tout_droit` (cap sans toucher à rien), `bosses_droit` (tout droit, freiné, en cadence), `elan` (figures selon vitesse et pente), `arriere` (ski en arrière), `DUREE=600 tests/banc.sh ressenti pur|poudre|figures|descente` (temps de réponse, esquive, rotations, touches données trop tôt ; poudreuse contre piste ; réussite de chaque figure par un débutant, un moyen et un bon joueur ; temps entre deux moments forts), `camera_bosses` (la caméra monte-t-elle et descend-elle trop dans les bosses ?). Murs : `batiments`, `voisins` (immeubles qui se chevauchent, abordés depuis le toit du plus bas).

## Traces gardées et partagées

`scripts/memoire_neige.gd` garde les traces par secteur de 256 m dans le dossier du joueur (`user://neige/`), 96 ko au plus par secteur : les plus vieilles s'effacent, et là où beaucoup sont passés chaque trace est plus légère. Elles se redessinent au chargement
et en route, calculées sur un autre cœur. Avec « Traces partagées » (réglages, Oui au départ), elles partent vers le relais (`relais/neige.js`) par petits paquets anonymes, et celles des autres arrivent secteur par secteur. Sans Internet, tout marche avec les seules traces de l'ordinateur.

## Agrandir le terrain

Le terrain est cousu à partir de quatre zones de 4 km (`zones/A` à `D`). Pour une zone : `tools/fetch_zone.sh`, `build_zone.py`, `steepen`, `make_lowpoly_terrain`, `make_moguls`,
`place_rocks`, `make_glades`, `make_jumps`, `make_village` ; puis pour l'ensemble `stitch.py zones data`, `make_itineraires.py data` (une seule fois après `stitch.py`), `place_monde.gd` (lieux et étoiles), `make_asperites.py data` (après `make_parc.py` s'il est refait, voir plus bas), `bake_sun.py data`, `bake_glow.py data`, `make_map.py` et les médailles.

Les petites formes des pistes viennent de `make_asperites.py data` : toutes les bosses, jusqu'au bord des pistes (`--seule=nom` ou `--seule=bosses` : ces pistes seulement), aspérités (petits envols dès 50 km/h environ), bords de piste (la poudreuse dépasse la piste de 27 à 57 cm).
La neige des pistes vue de près (passages de skieurs, bourrelets, neige brassée ou raclée) : `make_groom.py data` puis `make_piste.py data`. `make_piste.py data etat` est à refaire après un changement de relief, de pistes ou de remontées ; `make_piste.py data images` ne refait que les deux images qui se répètent. Il lit le relief fini et complète
`data/moguls.bin` ; relançable sans empiler (les bosses d'origine sont gardées dans `tools/bosses_base.bin`). À relancer si les pistes, les tremplins, les lignes de chrono ou le relief changent. Contrôles : `tests/banc.sh asperites`, `tests/banc.sh bords` (se poser pile dessus). Aussi : `batons` (bâtons qui sautent), `cables_chute` (quitter un câble debout).

Le snowpark se pose en dernier : `make_parc.py data` (relançable : il repart toujours du terrain sans parc gardé dans `tools/parc_base.npz`, refait tout seul si `data/` sort de `stitch.py` ; `--plan` montre les vols sans rien écrire), puis `make_map.py`. Les formes des sauts sont dans `data/parc.json`, lues par `scripts/parc.gd` pour l'image et pour la glisse. Contrôles : `tests/banc.sh parc`, et `tests/banc.sh parc_vols --part=0/3` (puis 1/3 et 2/3) : chaque saut trop lent, juste et trop vite, droit, avec 360 et avec salto, puis 18 descentes complètes.

## Données et licences

- Relief : © IGN (RGE ALTI® ; LiDAR HD pour Peisey-Vallandry, Tuffes, Clair Blanc et Combettes) ; paysage lointain (`data/loin*`) : © IGN, RGE ALTI®, modèle de surface, hauteur des arbres LiDAR HD et Corine Land Cover 2018 (Union européenne, SDES), pris sur la Géoplateforme (data.geopf.fr), licence ouverte Etalab 2.0 ; au-delà de la frontière : Copernicus GLO-30 © DLR e.V. 2010-2014 et © Airbus Defence and Space GmbH 2014-2018, fourni dans le cadre de COPERNICUS par l'Union européenne et l'ESA.
- Pistes, remontées, bâtiments : © contributeurs OpenStreetMap (ODbL).
- Sapins, rochers, remontées, matériel de ski : modélisés pour ce jeu dans Blender (`tools/make_nature.py`, `make_station.py`, `make_gares.py` pour les gares, `make_outfit.py`).
- Vie des villages (entrées, vitrines, bancs, bûches, balcons habités, cheminées, voitures sous la neige) : modèles par `python tools/make_decor.py models/decor.glb` (demande `bpy`, reprend le début de `make_gares.py`), puis import ; places par `DUREE=300 tests/banc.sh tools/place_decor.gd` (écrit `data/decor.bin`, environ 15 s ; à relancer après `gens.json`, ou si le relief, les pistes, les remontées ou les façades changent ; il efface d'abord l'ancien fichier : s'il échoue, le reprendre dans git). Dessin : `scripts/decor.gd` (`PORTEE`, `OMBRE`, volumes durs `DUR`, enseignes inventées `MOTS`). Contrôles : `tests/banc.sh decor`, `shaders` ; images `tests/vues_village.gd` ; coût `tests/cout_village.gd` (avec écran).
- Arbres de la qualité Haute (`models/arbres_*.webp`, `data/arbres.bin`) : branches composées par `tools/make_arbres.py` à partir des rameaux et écorces scannés « Fir Tree 01 » et « Pine Tree 01 », Poly Haven, CC0 ; les branches nues du mélèze sont dessinées par l'outil.
- Textures de roche `data/roche_bancs.webp` et `data/roche_dalle.webp` : tirées de « Cliff Side » (James Ray Cock, Jenelle van Heerden, Dario Barresi) et « Dark Rock 02 » (Amal Kumar), Poly Haven, CC0. Rouge et vert : la pente ; bleu : la clarté.
- Rochers d'Ultra (`data/scans*`) : `tools/make_scans.py SORTIE SCANS` à partir de « Mountainside » (Dario Barresi, Rico Cilliers) et « Boulder 01 » (Rico Cilliers), Poly Haven, CC0 (glTF 2K, `SCANS/mountainside/` et `SCANS/boulder_01/`) ; demande `bpy`, `libigl` et `scikit-image`. Copier les cinq fichiers dans `data/`, puis import (les `.import` des deux images : VRAM et mipmaps). Contrôle : `tests/banc.sh roches --scans`.
- Passages entre les rochers : `godot --headless --path . -s tools/haut.gd -- /tmp/haut.f32`, puis `tools/make_couloirs.py data /tmp/haut.f32` (5 min), après `place_rocks.py` et `degage_pistes.py`, puis `make_ombrage.py data`. Contrôle : `tests/banc.sh pointe` et `pointe --scans`.
- Matières des murs `data/mur_*.webp` (`tools/make_murs.py`) : tirées de « Weathered Plank Siding » (Dimitrios Savva), « Old Planks 02 » et « Yellow Plaster » (Rob Tuytel), « Old Stone Wall » (Charlotte Baglioni), Poly Haven, CC0. Rouge et vert : la pente ; bleu : la clarté.
- Police : Barlow Condensed (OFL, `fonts/OFL.txt`).
- Sons : fabriqués par `tools/make_sounds.py` à partir de vraies prises du domaine public (CC0), rangées dans `tools/sons_src/` ; auteurs et licences dans `tools/sons_src/CREDITS.md`. Seuls les petits signaux de l'écran et les accords des figures (`make_bravo.py`) sont synthétisés. Dosage : `GAINS` (boucles) et `DOSE` (chocs) dans `scripts/ski_audio.gd`. Mesurer le résultat : `tests/son.sh dossier` enregistre le vrai son du jeu par situation, `tools/ecoute.py --img=dossier dossier/*.wav` donne niveaux, notes parasites, répétitions, continuité, et les images du spectre.
- **La montagne selon l'endroit** (`scripts/ambiances.gd`) : murmure et couverts près des gens (`data/gens.json`), neige qui tombe d'un vrai sapin et mésange en forêt, roulement des galets quand un vrai siège passe le pylône le plus proche, corneille ou cloches ailleurs, tir préventif très loin au-dessus de 1 900 m (deux ou trois par heure au plus). Un seul lieu à la fois : l'ancien s'éteint, puis le suivant entre ; tout baisse quand on va vite. Volumes dans `FORCE`. Refaire ces sons seuls : `make_sounds.py lieux`. Contrôle : `tests/banc.sh ambiances 0/3` ; à l'oreille : `tests/son.gd -- dossier terrasse foret remontee sommet` (avec `LIEUX=1`, les sons de lieux seuls).
- Personnage : MakeHuman / MPFB2 (assets système CC0), généré par `tools/make_human.py`, habillé par `tools/tenue/` (tissus simulés dans Blender) puis `tools/make_outfit.py` ; tout est relancé par `tools/tenue/fabrique.sh`. Retouches finales sans Blender : `tools/tenue/finitions.py` (bas du pantalon, gants, sangles du sac).
- Skis, fixations, chaussures et bâtons détaillés : modélisés pour ce jeu par `tools/make_materiel.py models/` (`pip install bpy`), aucun modèle tiers, aucune marque ; `gear_leger.glb` garde les modèles simples pour Légère et Très légère. Casque noir de départ détaillé : `tools/make_casques.py --origine models/casque_origine.glb`. Après un changement du skieur ou des bâtons : `godot --headless --path . --import`, puis `godot --headless --path . -s tools/bake_mains.gd`.
- Casques et bonnets au choix : modélisés pour ce jeu par `tools/make_casques.py` (`python3 tools/make_casques.py models/casques.glb`, avec `pip install bpy`), aucun modèle tiers, aucune marque.
- Autres skieurs : même corps et mêmes vêtements que le joueur, allégés en 3 niveaux par `tools/bake_foule.gd` puis `tools/make_foule.py` (écrit `data/foule.bin` et les passagers assis `tools/assis.json`, repris par `tools/make_station.py`).
- Au bout d'une piste, un skieur prend la suivante, va à la file d'un télésiège, déchausse près des maisons ou s'arrête au bord (`data/gens.json`, écrit par `tools/place_gens.gd`, environ 6 min, à relancer si le relief, les pistes, les remontées ou `data/village.json` changent). Personne n'apparaît ni ne disparaît sous les yeux du joueur ; quand c'est inévitable, en fondu (`foule_fondu.gdshader`, posé seulement le temps du fondu).
- Gens à pied, à table, en file ou qui discutent : `scripts/passants.gd`. Même corps que les skieurs ; les mouvements sont composés par `tools/bake_passants.gd -- DOSSIER` puis rangés par `tools/make_passants.py DOSSIER data/foule.bin data/passants.bin` (à relancer après tout nouveau `foule.bin`, avec `tools/foule_pose.json`, que `bake_foule.gd` réécrit) et joués par la carte graphique (`foule.gdshaderinc`).
- Snowboardeurs (cinq des vingt-quatre skieurs, `Crowd.SURF`, et un sur cinq dans les files) : même corps, tenue plus ample, planche et fixations modélisées pour ce jeu, aucune marque. Dans un même DOSSIER : `bake_foule.gd` dans `DOSSIER/foule` (puis `git checkout tools/foule_pose.json`), `tools/bake_surf.gd` dans `DOSSIER/surf`, puis `python3 tools/make_surf.py DOSSIER data/surf.bin data/surf_mouv.bin` (demande `bpy`). À refaire après tout nouveau `foule.bin`. Planche des poses : `tests/surf_img.gd` ; en jeu : caméras `surf`, `surfface`, `surfcote`, `surfpied`, `surfassis` de `tests/vues.sh`.
- Contrôles : `tests/banc.sh foule --duree=150` compte les apparitions et disparitions visibles, les gens figés ou dans un mur ; `tests/foule_img.gd` fait des images.

## Paysage lointain

Au-delà de la zone skiable (8 × 8 km), la montagne est une maille fixe faite d'avance, plus vraie et moins chère que l'ancienne : `scripts/loin.gd`, `shaders/loin.gdshader`.
- `data/loin.bin` : le vrai relief sur 82 km, en deux finesses (263 000 triangles, 50 000 en « Légère » et « Très légère »). `make_loin.py` calcule d'abord ce qui se voit depuis la zone skiable (un cinquième du paysage) et les crêtes qui s'y découpent : les points vont là, presque aucun derrière.
- `data/loin_pente.jpg` (pentes à 6 m près du bord, puis de plus en plus larges), `loin_sol.jpg` (rouge : part de roche, d'après la pente, la forme et l'exposition ; vert : part de forêt, relevée au lidar ; bleu : part de ciel visible), `loin_soleil.jpg` (ombres, une ambiance par couleur). La formule qui place un point dans ces images est écrite deux fois : `loin_uv` dans `shaders/loin.gdshaderinc` et `vers_m` dans l'outil.
- `shaders/loin.gdshaderinc` découpe ces parts en vraies taches de roche, de neige et d'arbres tant qu'un pixel est assez petit, puis rend leur moyenne : rien ne clignote. La zone skiable vue de loin (`terrain.gdshader`, `kl`) s'en sert aussi, au-delà de 2 800 m.
- `data/loin_arbres.bin` : 97 000 arbres à leur vraie place, jusqu'à 1 400 m au-delà du bord (une image par arbre en Haute, `loin_arbre.gdshader` ; sapins à facettes, moins loin, dans les autres qualités, `loin_sapin.gdshader`).
- `data/mid_low.f32` (16 km, 16 m) est relevé sur cette maille : les maisons de la vallée sont posées dessus. Au bord même, l'altitude n'a pas bougé.
Tout refaire (environ 15 min et 5 Go de mémoire) : `tools/fetch_loin.sh DOSSIER` (800 Mo), puis `python3 tools/make_loin.py DOSSIER data`. Après un changement de relief de la zone skiable, `python3 tools/make_loin.py DOSSIER data vue soleil` suffit pour les ombres.

## Pour le développement

- **Rochers** : `scripts/rocks.gd` (pose, collisions, huit formes : quatre blocs, et quatre **massifs** à bancs et joints pour tout rocher de plus de `GRAND` = 3,2 m, sauf en Très légère (`_simple`), où l'image et le contact gardent les blocs ; quatre finesses choisies bloc par bloc selon la distance : `PRES`, `MOYEN`, `LOIN`), `shaders/rocher.gdshader` (blocs, talus de neige, parois ; version allégée `LEGER` quand la neige est au niveau le plus bas) et `shaders/roche.gdshaderinc` (pose sur le sol affiché, neige commune avec le sol).
  Réglages : couleurs et neige en tête de `rocher.gdshader` (`SOMBRE`, `CLAIR`, `TRAIT`, `TIENT`). Modèles (`roches.bin`) et collisions (`roches_sdf.f16`, `roches_grands.f16` pour les massifs) : `python3 tools/make_roches.py data` (demande `bpy` et `scikit-image`, 3 à 5 min), toujours ensemble.
  Après tout changement de `cliffs.bin` : `python3 tools/make_bords_parois.py data`, puis `python3 tools/make_parois.py data`. Contrôles : `tests/banc.sh roches` (ce qu'on touche est ce qu'on voit), `tests/banc.sh cailloux`, `tests/banc.sh pose_roche` (skis enfoncés, arrêts nets sans cause visible).
- **Parois** : `cliffs.bin` ne donne que de grands triangles (8,5 m). À moins de 200 m, `scripts/parois.gd` redessine chacun en maille fine, soulevée en bancs, fissures et ressauts (`shaders/paroi.gdshaderinc`) ; le relief s'éteint avec la distance et plonge sous la neige au bord libre de la roche (`data/paroi_bord.png`).
  **La même formule est écrite deux fois**, `pa_relief` (image) et `Parois.relief` (glisse) : tout changer ensemble, puis `tests/banc.sh sol` et `pose_roche`. Relief plafonné à 1,5 m : au-delà, les skis entreraient dans la roche. Selon la qualité de la neige : rien en Très légère, moitié en Légère, 60 % en Moyenne, tout en Haute.
  `python3 tools/make_parois.py data` refait `roche_relief.png` (motif de 32 m, calculé) et `paroi_bord.png` ; `--relief` pour le motif seul.
  Tout nouveau shader se vérifie avec une vraie image : sans écran, Godot n'annonce ni un nom d'uniform repris en paramètre, ni un `POSITION` écrit dans une seule branche.
- `tools/prepare.py` régénère `data/` ; `tools/make_lowpoly_terrain.py` taille le relief en facettes ; `tools/place_rocks.py` pose les rochers et les bosquets d'altitude (les vrais sapins sont dans `data/trees.f32`, les ajoutés dans `data/groves.f32`).
- `tools/bake_sun.py` calcule les ombres des montagnes et des nuages de la zone skiable pour chaque ambiance (à relancer si le relief change, puis `make_loin.py DOSSIER data soleil`, `bake_heures.py data` et `pack_heures.gd` pour le matin et midi) ; `tools/bake_mains.gd` tire du skieur les mains de la vue « dans ses yeux ».
- Nuages : `python3 tools/make_ciel.py data` (4 min ; ajouter `cumulus` ou `voile` pour n'en refaire qu'un), puis import. Tirés au sort par le programme, aucun téléchargement. L'outil affiche le nombre d'amas : la première valeur de `nues` (`Mood.M`) doit en être une fraction entière, et si le soleil d'une ambiance change, reporter sa position dans `SOLEILS`.
- Capture : `godot --path . -- --shot=out.png --sim=25 --route=Belvédère,Cachette --vmax=70` (`--mood=0|1|2` : ambiance ; `--profil=1 --frames=999` : triangles par famille d'objets ; `--mesure=1 --frames=999` : temps de rendu, `--sans=rochers` pour masquer une famille).
- Essai du slalom par le pilote automatique : `godot --headless --path . -- --sim=300 --log=1 --slalom=1 --vmax=65`.

**Tester la fluidité** (Réglages) : le jeu descend seul à cinq endroits, synchro verticale coupée, et donne images par seconde, pire centième, temps de la carte et du processeur (`scripts/bench.gd`). Le rapport donne aussi la qualité et le nombre de pixels calculés.

**Qualité** (Réglages, ou `--qualite=0..3`) : Très légère (d'office sur une puce intégrée et dans la version PC léger), Légère, Moyenne, Haute. Réglages → « Choix détaillés » règle neuf points un par un (`Aisance.DETAILS`, enregistrés en `d_…` ; changer la qualité générale les efface). Tout ce qui change est dans `main.gd:_quality` et `scripts/aisance.gd` : nombre de pixels au plus, distances d'affichage, ombres, finesse du terrain, particules. Aux deux premiers niveaux, la résolution de la 3D baisse toute seule sous 42 images/s et remonte quand ça va mieux. « Très légère » a sa version du shader de terrain (`LEGER` dans `terrain.gdshader`) : changer l'un sans l'autre fait diverger les couleurs.
**Petite vue** : en Très légère (et en Légère avec le rendu simplifié), la montagne est peinte dans une petite image à part (`Aisance.petite`), lissage et couleurs compris, puis agrandie sous l'interface. Pour régler ou mesurer la vue 3D, passer par `aisance.vue()`, `aisance.carte()` et `aisance.coupe()` (plan ouvert), jamais par `get_viewport()`. Dans cette qualité, l'ombre des rochers vient de `Rocks.suit` : les rochers à moins de 78 m, posés à part. Celle des sapins vient de `Forest._pick` (`solo`) : un par un, seulement ceux dont l'ombre peut tomber à moins de 50 m. Si l'image reste sous 42 images/s avec la résolution au plancher, le décor s'allège en deux fois (`Aisance.secours`, appliqué par `main.gd:_secours`) ; on revient en arrière au plus tôt cinq minutes après. En Très légère, trois façons de la peindre (native, contours natifs, agrandie), choisies toutes seules selon la carte : voir le haut de `aisance.gd` et `contours.gd` ; `--facon=0..2` pour l'imposer, contrôle `tests/facons.gd`.

**« Rester fluide »** (Moyenne et Haute) : si la carte graphique passe sous 40 images/s, `Aisance.juge` choisit un palier de `PALIERS` (part de la définition de l'écran, portée des ombres), que `_palier` (`main.gd`) applique ; `prix` estime ce que coûte chacun et se corrige en mesurant. Un palier plus beau qui n'a pas tenu attend avant d'être réessayé.
**Petite carte** : ses tracés sont dessinés une fois sur une feuille plus grande que le disque, qui glisse (`MapView._mini_traces`) ; appeler `refresh()` et non `queue_redraw()` quand son contenu change.
**Arbres réalistes** (`Sapins` sur « Très détaillés », donc en Haute) : `scripts/arbres.gd`, `shaders/arbre.gdshader`, `shaders/arbre_loin.gdshader`. Même forêt, mêmes places que dans les autres qualités ; `Forest.vrai` change les modèles et les matières. Près (22 m) environ 10 000 triangles (dont une bonne part pour la neige), moyen (52 m) 1 000 à 2 000, « tuile » (95 m) 400, au-delà une image par arbre, deux triangles, éclairée par son relief et toujours tournée vers l'œil ; la relève se fait arbre par arbre, en fondu sur 6 m. Entre près, moyen et « tuile », branche par branche sur 10 m : les branches et touffes gardées doivent être **les mêmes, aux mêmes places**, sinon la neige saute. Ombres : vraies aiguilles à moins de 30 m, puis des triangles pleins, puis l'image. **Neige des branches** : de près, chaque branche porte un vrai coussin (`coussin` dans `make_arbres.py`, matière 0,8), bombé d'après `arbres_neige.webp` (pente en rouge et vert, épaisseur dans la transparence) ; plus loin, la même image blanchit la branche, avec le même seuil (`arbre_seuil`), donc les mêmes contours. Un coussin reste toujours un peu au-dessus de la branche et s'efface avant le bord de sa maille (`BORD`, matière 0,72) : sinon il est coupé par des arêtes droites, comme du papier. Les pins cembro n'ont pas de coussin : modèle simple et neige peinte (bleu de `arbres_nor.webp`), qu'il trouve plus beaux ; essayés avec coussins, ils avaient l'air de pop-corn. Vue par-dessous, une branche de sapin laisse encore deviner sa neige, sinon le haut de l'arbre devient noir. Coût des arbres proches : `tests/cout_arbres.gd`. Ce seuil change avec l'arbre et avec le vent (`VENTE`). Pour tout refaire : `make_arbres.py SRC textures modeles` (`neige` au lieu de `textures` ne refait que la neige ; toujours refaire `modeles` après), import, `bake_arbres_loin.gd -- SRC/loin` (avec image), `make_arbres.py SRC loin`, import ; `SRC` contient les images 2k des deux arbres de Poly Haven. Les `.import` doivent garder `compress/mode=2`, les réductions et `high_quality=false` (l'autre format triple le temps d'image sans carte graphique) ; celui de `arbres_neige.webp`, `fix_alpha_border=false`. Contrôle : `tests/banc.sh arbres`. La lumière qui va avec : `Mood.vraie`.

**Traverser un arbre** (toutes qualités) : seul le tronc arrête, le feuillage freine selon l'endroit (`Forest.touche`). Les branches s'écartent du skieur et reviennent en se balançant (`Forest.passe`, `shaders/branches.gdshaderinc` : souplesse, force et rythme du ressort en fin de fichier). Contrôle : `tests/banc.sh feuillage 1`.

**Forêt au loin** : `Forest.DENSE` (0 comme relevée, 1 un peu plus dense, 2 nettement), ou `--foret=0..2` pour comparer. Les silhouettes de loin sont taillées par `scripts/sapin_loin.gd` ; au-delà de 300 m, des sapins d'appoint sans collision
(`Forest._fill`, gardés dans `user://foret_loin.bin`) resserrent les groupes, puis s'effacent bien avant qu'on arrive ; l'ombre du sous-bois est dans `terrain.gdshader` (`v_bois`). « Très légère » n'a pas d'appoint. Tout ce qui se touche reste dans `forest.xs`.
**Limite d'images par seconde** : Écran (synchro verticale), 30 à 144, Sans limite.
Mesures : `tests/banc.sh cpu` (temps processeur, fonction par fonction), et avec image `. tests/env.sh; ecran --rendering-method mobile --fixed-fps 30 -s tests/perf.gd -- --sim=0.01 --perf=1 --qualite=0 --sans=ombres,terrain` (coût de chaque famille ; insensible aux autres programmes de la machine).

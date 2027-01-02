# Journal

La plus récente en haut. Format : date, titre, puis deux à cinq lignes : ce qui a changé, ce qui a été vérifié, ce qui reste.
Le détail est dans git (`git log`).

## 2027-01-02 · 0.9.8 · On sent mieux la pente quand c'est raide

- Demandé : « qu'on se rende un peu mieux compte de la pente ». Film avant/après accepté (« Oui, les deux »).
- Caméra, toutes qualités : elle plongeait autant que la pente (41° sur l'Aiguille Rouge), ce qui l'aplatissait ; plonger plus, essayé, est pire. Regard limité à 28°, horizon en haut de l'image, skis toujours visibles. Rien ne change en pente douce.
- Neige, Haute et Ultra : rigoles et stries dans le sens de la pente, hors piste au-dessus de 28°.
- Vérifié : `cadrage` (trois parts, comme avant), `regard`, `camera`, `camera_foret`, `vol_qualite`, `ultra`, `amis`, images en Haute et en Ultra. Prix de la neige : au plus 2 % (rendu logiciel, même image). Pas joué à la main ni sur une vraie carte graphique ; seule la lumière de grand bleu a été regardée.

## 2027-01-02 · 0.9.7 · Plus de traits droits dans la poudreuse en altitude (sa capture en Ultra, sous l'Aiguille Rouge)

- Cause la plus probable : la neige que le vent fait courir au sol (au-dessus de 2 380 m) est dessinée par cases ; selon l'arrondi de la carte graphique, deux cases voisines ne se raccordaient plus. Reproduit ici en imitant cet arrondi : mêmes traits. Tous les bruits posés sur le monde sont raccordés exactement (`floor(i + 1.5)`), et cette neige soufflée s'efface au-dessus de 35 à 47 degrés, où elle s'étirait en barres.
- Vérifié : `raccords` (nouveau), `ultra`, images avant/après en Ultra, sol compilé dans toutes les qualités et les deux rendus. `vol_qualite` signale un défaut (carré et sol, skieur en l'air), déjà là sans ces changements. Jamais vu sur une vraie carte NVIDIA : attendre son avis.
- Il dit des falaises en pierres scannées : « mieux qu'avant, en tout cas ».

## 2027-01-02 · 0.9.6 · Pied des arbres et ceinture du sac (sa capture en Ultra : « bizarre un peu non ? »)

- Buttes de neige éclatantes à l'ombre : le sous-bois lisait l'ancienne carte d'ombre, sans Peisey, donc au mauvais endroit (`Annexe.tex`). Bande claire peinte tout autour du pied des troncs : retirée, l'écorce entre droit dans la neige. Ceinture et bretelles du sac en noir plat : leur creux mesuré valait 0, elles prennent maintenant la lumière comme la toile.
- Vérifié : images avant/après en Ultra, Haute et Très légère ; ultra, arbres, vol_qualite, menu. Pas retrouvé son endroit exact. Le bloc contre un tronc à gauche de sa capture est sans doute une pierre scannée : laissé.

## 2027-01-01 · 0.9.5 · Falaises en vraies pierres scannées (Ultra), et passages entre les rochers

- Accepté sur images (« Oui, mets en ligne »). En Ultra, les huit modèles de rochers viennent de deux vraies pierres scannées (Poly Haven, CC0), à l'image comme au contact ; parois et cailloux moins orange ; à l'ombre, la neige au pied des rochers n'est plus trop claire.
- Sa demande : « skier un peu entre » et « descendre de la pointe ». 5 197 passages ouverts (`make_couloirs.py`) : 11 996 rochers rapetissés, 3 981 retirés, dans toutes les qualités. Les dix sommets se descendent au robot (`pointe`, dans toutes les qualités), une chute de temps en temps sur les plus raides.
- Prix (peinture, rendu logiciel, même partie) : + 4 % au pied des Arandelières, − 18 % sous l'Aiguille Rouge, avec 20 % de triangles en plus. Jamais mesuré sur une vraie carte graphique.
- Vérifié : roches, cailloux, chutes, pose_roche, tri_rochers, ultra, vol_qualite, etats, menu, masquage, melange, couloirs. Reste : certaines faces étirées de tout près ; une remontée brusque (1,6 m) sur un rocher vue une fois en plus de 400 essais. `test_fluidite` : le skieur du test reste coincé en forêt une fois sur deux, déjà le cas en 0.9.4 (forêts serrées), à corriger.

## 2027-01-01 · 0.9.4 · Des forêts serrées comme aux Arcs, où l'on peut skier

- Demandé : forêts plus denses, et l'ambiance de ses quatre photos de sous-bois. Densité choisie sur images : la moitié de moins que le premier essai. Puis : « agrandir un peu les arbres » (+ 10 %, `grandit`).
- 218 000 arbres ajoutés d'après le relevé laser (`make_bois.py`), Peisey compris : 110 par hectare en pleine forêt (211 au premier essai, une cinquantaine avant). Troncs nus en bois serré, arbustes givrés, passages qui descendent entre les arbres. Rien de plus sur les pistes, couloirs, itinéraires, ni sur l'élan et la réception des trois grands sauts.
- Coussins de neige et troncs couchés : au pied des arbres seulement, on les aurait traversés.
- Dans les bois, hors couloirs (`dans_bois`, robot au clavier, 200 m) : 50 descentes sur 80 sans accroc à 40 km/h (23 avec la densité du premier essai, 61 dans l'ancienne forêt clairsemée).
- Prix (rendu logiciel, avec et sans les nouveaux arbres) : Très légère pareille, Haute au plus 4 % en forêt ; premier lancement plus long d'une dizaine de secondes ici. Ultra pas mesurée.
- Médailles refaites sur les 59 parcours de forêt et de hors-piste : 53 plus dures, 5 plus faciles ; calculées avec deux densités mises ensemble et avant d'agrandir les arbres (les couloirs n'ont pas bougé). Départs lancés pas remesurés.
- Vérifié : `arbres`, `masquage`, `arbres_absents`, `feuillage`, `vol_qualite`, `ultra`, `menu`, `arrivees`, `retour`, `decor`, `ping`, `chutes` (sapins, raides), `test_fluidite`, `grands_sauts` au Planay (35 octuples), images en Haute aux Arcs et à Peisey.
- À savoir : 62 sapins touchent un câble (60 avant) ; pas joué à la main ni sur une vraie carte graphique.

## 2027-01-01 · 0.9.3 · Le ping se partage entre amis, avec une colonne de lumière

- Demandé : « pk pas » pour voir les pings des amis, et « une lumière au dessus du ping, un peu comme dans fortnite ».
- Chaque ami a son ping, à sa couleur et avec son pseudo : dans la montagne, sur le plan et sur la petite carte. Celui qui rejoint la partie voit ceux déjà posés. Une ancienne version du jeu les ignore sans erreur.
- Colonne de lumière de 420 m au-dessus de chaque ping, qui s'efface quand on arrive dessus.
- Vérifié : `ping_amis` (nouveau, trois joueurs, vrais échanges), `ping`, `reseau`, `amis`, `amis_etats`, `chrono_ami`, `masquage`, `menu`, `anglais`, `discret` ; images de jour et de nuit, rendu complet et simplifié. Pas essayé : deux vrais PC par le relais, vraie carte graphique. En plein jour la lumière est plus pâle que la nuit ; deux pings très proches mêlent leurs textes.

## 2027-01-01 · 0.9.2 · Un ping sur le plan, et les grands sauts en points noirs

- Demandé : « un système de ping sur la map, qu'on verra quand on joue », et des « points noirs discrets » là où sauter pour les octuples corks.
- Clic droit sur le plan (P, ou Y à la manette) : ping ; clic droit dessus : enlevé. En jouant, une épingle rose à sa place dans la montagne et la distance, au bord de l'image si l'endroit n'y est pas ; aussi sur la petite carte. Éteint quand on arrive, revenu quand on repart d'en haut. Le clic gauche ne change pas.
- Trois points noirs : Gurraz, Arandelières, Planay. Viser l'un d'eux montre le chemin du robot ; cliquer dessus fait partir du départ conseillé, ping posé sur le saut.
- Vérifié : `ping` (nouveau), `menu`, `anglais`, `plan`, `carte`, `discret`, `retour`, images du plan et du jeu en rendu simplifié. Pas essayé : vraie manette, ping partagé entre amis (chacun le sien), vraie carte graphique. Chemins relevés à l'œil sur le plan du robot (à quelques mètres près) ; envols et départs exacts.
## 2027-01-01 · 0.9.1 · Skier dans les bosses comme de vrais skieurs

- Demandé : « on ne skie pas comme ça dedans normalement », en s'appuyant sur des vidéos. Film avant/après accepté (« c'est mieux, vas-y »).
- Un virage par bosse, moins d'une seconde, skis à 50° d'un côté puis de l'autre (35° avant), plus vifs au sommet qu'au creux ; buste droit face à la pente, mains basses, caméra plus calme (`_pivote_bosse`, `_mogul_turn`, `devers`).
- Trouvé en réunissant avec la 0.9.0 : flèche tenue à fond, les vrais virages freinaient tant qu'on allait moins vite qu'en fonçant tout droit (Bois de l'Ours 149 s contre 128 s). Corrigé (`RENDU`) : 113 s.
- Médailles : gardées sur dix pistes à bosses, à peine desserrées sur sept (jusqu'à 4 %) ; départs lancés pas remesurés.
- Vérifié : `bosses_ligne`, `bosses_droit`, `bosses_rythme`, `camera_bosses`, `corps`, `yeux`, `rejeu`, `cadrage`, `camera_foret`, `virages`, `batons`, `deborde`, `vol_qualite`.
- À savoir : coudes et genoux bougent plus sec dans les bosses (`corps` : coude 30 % des images, 18 % avant) ; foncer tout droit reste plus rapide sur Crêtes et Refuge, à cause des longues parties lisses ; le robot de `bosses_droit` reste coincé au nouveau départ de Clair Blanc (le robot au clavier, lui, y descend bien). Pas joué à la main.

## 2027-01-01 · Essais seulement · Où poser un octuple cork, sans triche

- Demandé : repérer et essayer les meilleurs endroits pour de très grands sauts, « vise l'octuple cork », départ plus haut pour gagner l'élan, « pas de triche ». Le jeu ne change pas.
- Essai neuf `grands_sauts` : un robot part d'un vrai départ, sans élan, et ne fait qu'appuyer sur les touches ; il cherche l'enchaînement de figures qui mène à l'octuple. Repérage avant : toute la carte en lignes droites, puis 920 cassures dans le moteur.
- Posé en 0.9.0 à trois endroits, rejoué à l'identique depuis le départ et dans la vraie boucle du jeu, sans frotter de rocher en vol : Col de la Gurraz (départ 4756, 5915 ; 8,2 s, 51 % d'élan, quatre figures avant), Arandelières depuis l'Aiguille Rouge (envol 3434, 3588 ; 7,8 s, 69 %, sept figures), Planay (départ 4669, 596, envol 5373, 115 ; 8,5 s, 85 %, dix figures). Nonuple posé aux trois. Gestes décalés de 0,08 s : 19 ou 20 sur 20 au dernier saut.
- Limites : le robot voit sa rotation parfaitement ; avec 0,15 s de retard, 20 sur 20 à la Gurraz, la moitié environ aux deux autres. Les touches gardées ne valent plus dès que la glisse ou le relief change (déjà arrivé deux fois, en 0.8.1 et en 0.9.0) : relancer la recherche. Vu en passant, pas étudié : quelques vols de plus de 14 s près de (4920, 5570), sans doute un corps coincé contre un rocher en l'air.

## 2027-01-01 · 0.9.0 · Peisey-Vallandry entier, et trois lieux refaits d'après le vrai terrain

- Demandé : « il manque tout Peisey », « plein d'endroits ne sont pas comme aux Arcs » ; accepté sur images (« rajoute tout »).
- **Peisey** : 10 × 10 km au lieu de 8 × 8. Relief, arbres et rochers relevés (LiDAR HD), villages de Vallandry, Plan-Peisey, Peisey et Nancroix, pistes jusqu'en bas (Aigle, Ours, Ourson, Poney, Morey, Combe, Écureuils, retours), remontées, départ du Vanoise Express, sept itinéraires en forêt, gens, traces, plan, montagnes du fond refaites autour. Tout est à part, dans `data/annexe/`, recollé au chargement (`annexe.gd`) : les fichiers du premier domaine ne bougent presque pas.
- **Lieux** : mini tunnel en haut de Combettes, entrée étroite de Clair Blanc avant les barrières, Tuffes sur son vrai relief (`make_lieux.py`). Cause trouvée : nos pistes étaient des rubans aplanis.
- **Médailles** refaites pour les 23 pistes changées et les 18 pistes à bosses de la 0.8.1, départs lancés compris ; un vieux record dont l'arrivée a bougé de plus de 200 m ne compte plus (il serait imbattable).
- Prix : chargement + 2 s, mémoire + 0,9 Go (mesuré sans écran). Très légère, rendu logiciel : + 1 % en forêt, + 6 % sur la piste (bosses de la 0.8.1 comprises, un seul essai) ; mémoire de la carte + 280 Mo ; pas mesuré sur une vraie carte.
- Vérifié : `tunnel`, `sol`, `vol_qualite`, `trous`, `bords`, `asperites`, `carte`, `plan`, `masquage`, `retard_masque`, `memoire`, `jour`, `anglais`, `telesiege`, `gares`, `departs`, `arrivees`, `toits`, `monde`, `foule`, `passants`, `decor`, `arbres`, `roches`, `coupe`, `vedette`, `slalom`, `retour`, `voie`, `recompenses`, `bosses_droit` (en virages 3 chutes, tout schuss 88), images en Haute, jeu empaqueté qui démarre.
- À savoir : un skieur de la file se retrouve dans une cabane vers (-1776, 2557) (`passants`, 1 défaut) ; façades inventées ; pas joué à la main, jamais essayé sur un vrai PC ni à plusieurs.
## 2027-01-01 · 0.8.1 · Bosses refaites d'après de vraies photos, et bosses sur Edelweiss

- Demandé : « les bosses sont pas comme dans la vraie vie », « les bosses s'empilent ». Accepté sur images et film (« rajoute tout »).
- Chaque champ part de bosses bien espacées, puis des centaines de skieurs simulés le creusent et y déposent la neige (`champ_bosses.py`) : buttes arrondies, creux qui se rejoignent, marques de skis dans le sens du passage (`make_raclures.py`). Bosses collées : 89 paires avant, 158 maintenant sur tout le domaine, mais deux champs ne se posent plus jamais l'un sur l'autre. Edelweiss en a dans sa partie la plus pentue (130 m de long).
- `AVALE` 2,5 → 2,25 : les nouvelles formes pardonnaient trop au tout schuss.
- Vérifié : `bosses_droit`, `vol_qualite` (0 défaut), `sol` (bon), images en Haute. Coût en Haute face aux bosses : + 2,6 % en rendu logiciel, pas mesuré sur une vraie carte. Pas de marques de skis en Très légère, pas regardée en image. Pas joué à la main.
- Reste : médailles des pistes à bosses, à refaire une seule fois avec Peisey (fil « lieux ») ; la façon de skier dans les bosses (« on ne skie pas comme ça dedans normalement »), en cours.

## 2027-01-01 · 0.8.0 · Slalom et chronos : ce qui clochait, trouvé et corrigé

- **Médailles inégales** : sur 47 pistes sur 107, la meilleure de six descentes d'un robot au clavier n'avait pas le bronze, et sur d'autres il avait l'or. 69 pistes corrigées (bronze et argent surtout ; l'or reste dur). Forêts et itinéraires inchangés.
- **Départ lancé** : franchir la ligne à 95 km/h faisait gagner jusqu'à 7 s (Piste à Steph 22,9 → 16,2 s), et R ne permettait plus de battre ce temps. Compté maintenant (« Départ lancé : + 1,9 s »), mesuré sur les 152 parcours ; les vieux records pris lancés reçoivent la même correction (l'ancien temps reste dans « brut »).
- **Affichage** : sur dix parcours, un autre chrono prenait la place du nôtre (jusqu'à 25 s). Sans record, l'écart avec la prochaine médaille s'affiche aux intermédiaires. Un lacet coupé coûte du temps au lieu d'arrêter la course ; un très gros l'arrête toujours.
- **Hors-piste** (sa demande) : ligne rouge à la limite (90 m, 26 m en forêt), visible seulement quand on s'en approche ; le chemin reste allumé pendant la course ; chrono rouge au-delà, à la place de « Reviens sur la piste ».
- **Slalom** : 37 portes au lieu de 32, à 30 m sur le plat et 42 m dans le raide (plus de coups de frein forcés), refait après les virages vifs de la 0.7.5. Flèche du haut tenue jusqu'en bas : plus jamais de médaille (6 essais). Porte manquée : 3 s ; au-delà de deux, pas de médaille. Robots au clavier : appliqué 109 à 117 s, très engagé 91 à 98 s. Médailles 95 / 106 / 118 s. Les anciens records du slalom ne comptent plus. Morey : bronze 37,5 s (trop dur).
- Vérifié : `slalom`, `vedette` (nouveaux), `coupe`, `retour`, `voie`, `chrono_ami`, `etats`, `hasard 1`, `melange`, `menu`, `anglais`, `sauvegardes` ; images de la limite. Pas joué à la main ; coût de la ligne pas mesuré sur une vraie carte.
- À savoir : si bosses, pistes ou relief changent, refaire médailles et départs lancés. `raccourci` signale 82 pistes longées dans la poudreuse (79 avant) : permis exprès hors des bosses depuis la 0.2.11.
## 2027-01-01 · 0.7.6 · Snowpark : de la place entre les modules

- Demandé : « le snowpark est pas bien, les bosses s'empilent ». Cause mesurée : les modules ajoutés le 23 décembre étaient posés dans la réception des précédents (ligne noire : 10 m entre le step-up et la spine, 3 m entre la spine et le rail).
- Six arrêts par ligne au lieu de huit, 32 à 66 m de neige libre entre deux (`ESPACE` dans `make_parc.py` refuse moins de 30). Une seule rangée de rails, deux par ligne côte à côte, au bord du plongeon ; trois rails ou box retirés. Tailles des sauts et vitesses presque inchangées. Pente de fond, damage, ombres et plan refaits autour du parc seulement.
- Vérifié, comparé à avant : `parc`, `parc_vols` (0 chute sur 196 sauts et 18 descentes), `parc_fou`, `figures_rails` (saltos en sortie de rail : 12 essais réussis sur 42, contre 7 sur 60), `sortie`, `anglais`, images en Haute. `figures_dures` arrêté avant la fin (trop long). Pas joué à la main.

## 2027-01-01 · 0.7.5 · Des virages toujours vifs

- Demandé : « les virages devraient être toujours vifs ». Mesuré avant (`virages`, nouveau) : mou partout, et de plus en plus avec la vitesse ; ↑ tenu, 3 s pour tourner de 45° à 90 km/h et 1,2 s pour changer de côté.
- Maintenant 0,8 à 1,2 s pour 45° et 0,4 à 0,5 s pour changer de côté, de 30 à 150 km/h, sur piste, en poudreuse, avec l'élan et en arrière. En schuss il se relève un peu tout seul pour tourner. En l'air et sur les câbles, rien ne change.
- Vérifié : `bosses_droit` (en virages 10 chutes avant, 5 après ; tout schuss 74, puis 67), `corps`, `cadrage`, `camera_foret`, `batons`, `arriere`, `etats`, `brutal`, `sauts_payants`, `salto_touche`, `parcours`. Jamais joué à la main. Une tape courte dévie environ deux fois plus qu'avant.
- Reste : médailles pas refaites (robot : Cachette et Aiguille Rouge 3 % plus vite, Grands Mélèzes 14 %, Belvédère 2 % moins vite), à faire une seule fois après bosses, chronos et Peisey. Slalom : le pilote automatique, qui vise droit sur la porte suivante, frôle désormais la porte 1 (50 cm).

## 2027-01-01 · 0.7.4 · De vraies récompenses pour les énormes figures, plus de collection de lieux, moins d'étoiles

- Demandé : « laisser le joueur expérimenter », « de meilleures récompenses pour les grosses figures », pas de collection de lieux-dits (« on peut juste se téléporter »), « moins d'étoiles ».
- Trois tenues et cinq skis se gagnent en posant une figure énorme (`Monde.WEAR`, `Skis.FIGURES`), dès celles déjà réussies ; puis chaque salto de plus dans un cork donne des skis Obsidienne d'une autre couleur, sans fin. Rien ne dit d'avance quelle figure donne quoi. Les 22 tenues et 10 skis d'avant restent libres.
- Lieux tous nommés sur le plan, plus de compte, de « ? », de point jaune ni de message ; igloos, refuges et animaux se croisent sans être comptés ; seul le yéti reste un secret. Étoiles : 120 au lieu de 624, sur un saut ou dans un couloir (`eclaircit_etoiles.py`), 100 points chacune.
- Vérifié : `recompenses` (nouveau), `monde` (120 étoiles prises sur 120), `menu`, `collection`, `plan`, `fete`, `sans_fin`, `sauvegardes`, `discret`, `anglais`, images. Pas essayé : deux versions différentes du jeu en multijoueur (l'ancienne montre d'autres skis). Une tenue choisie par un ami n'est pas contrôlée.

## 2027-01-01 · 0.7.3 · Moins de messages à l'écran

- Demandé : « souvent le jeu en dit trop, ça alourdit ». Retirés : skier en arrière, carres qui décrochent, nom de la caméra, « Son activé », « Départ … » (touche R, plan, remontées), chutes dont la cause se voit, touche T sur une piste. Raccourcis : remontée (« E : Vagère »), lieu découvert, nouvelle figure, étoiles, snowpark, fin du domaine. Touches et légende du plan : cinq premières parties seulement. Temps à battre : une fois par piste choisie.
- Vérifié : `discret` (nouveau), `retour`, `etats`, `menu`, `anglais`. Pas regardé en image, pas essayé à la manette. Panneau du chrono et slalom laissés au chantier en cours.

## 2027-01-01 · 0.7.2 · Obsidienne : une couleur et un son pour les énormes figures

- Demandé : « une autre couleur et son (peut-être obsidienne) pour les sauts comme septuple cork ». Septième niveau de fête, au-dessus de « légendaire » : lettres en verre noir taillé, reflets violets et bleus, liseré pâle pour rester lisible la nuit (`eclat.gdshader`) ; accord à part, une masse sourde puis un accord sombre en notes de verre (`obsidienne` dans `make_bravo.py`, `bravo_6.wav`).
- Seuil choisi ici : sept saltos et plus, quels qu'ils soient, ou 11 800 points (Sextuple Cork 2160 en arrière avec un grab). Chez un ami regardé, même couleur ; les grabs ne comptent pas, seul son nom est reçu.
- Vérifié : `fete`, `sans_fin`, `amis`, `menu` ; images de jour et de nuit, rendu complet et simplifié identiques. Son mesuré et vu, jamais écouté.

## 2027-01-01 · 0.7.1 · Neige comparée à ses photos

- Demandé après le test complet : la neige (piste et poudreuse) à côté de ses photos. Planche photo / avant / après envoyée, acceptée.
- En Haute : grain fin au lieu de taches bleues floues (`grain_h` dans `terrain.gdshader`), presque éteint à l'ombre où il faisait sale ; traces aux bords en miettes blanches (`miettes` dans `tracks.gdshader`, Ultra aussi). Gerbe à l'ombre blanche et bleutée, toutes qualités.
- Vérifié : `ultra`, `vol_qualite`, vues au soleil, à l'ombre, en forêt, au crépuscule. Prix en poudreuse, rendu logiciel : 1 % au plus ; rien mesuré sur une vraie carte.
- Exprès pas copié : les rayures de sa photo de piste (il préfère le damage net).

## 2027-01-01 · 0.7.0 · Test complet : trois agents, deux tours

- Demandé : un juge de l'image, un du plaisir de jeu, un de la fluidité, très exigeants, corrections entre les tours. Notes (tour 1 → 2) : arbres 5 → 7,5, lumière et ciel 6,5 → 8, roche 5 → 5,5, chrono 5,5 → 7 avant la dernière correction, prise en main 7 → 8, à-coups 7,5 → 8, chargement 6 → 7.
- Jeu : couper un lacet arrête le chrono (`_triche`), le jeu est libre dès la fin d'un slalom, messages jamais l'un sur l'autre, rappel des touches les cinq premières parties, appui bref sur Espace gardé, ligne Menu dans les touches.
- Image : la Haute prend les sapins d'Ultra de près, l'œil qui s'habitue à l'ombre, le ciel sans bande grise ; flocons fins, pins de loin enneigés, rochers lointains moins noirs, gerbe d'Ultra plus blanche. Passer de Haute à Ultra en jeu prend bien tous ses arbres.
- Fluidité : plus de gel à l'écriture des traces, rochers, câbles et jalons gardés d'un lancement à l'autre (fichiers vérifiés), immeubles sur trois cœurs, 30 images/s quand la fenêtre n'est pas devant, 21 Mo de moins à télécharger.
- Mesures en rendu logiciel : forêt en Haute + 1 à 6 % avant le tri plus serré des arbres (- 15 % de triangles sur eux). Roche d'Ultra en Haute essayée et écartée : + 30 % devant les rochers. Contrôles neufs : `coupe`, `honnete`. Rien essayé sur une vraie carte ni sous Windows.
- Reste : Vallée de l'Arc 3, serrer le virage de 20 m dans la neige arrête le chrono ; rochers proches encore en triangles ; sapins flottants près du skieur ; talons des skis enfouis à l'arrêt ; records gagnés avant en coupant, gardés.

## 2026-12-31 · 0.6.5 · Pylônes : on touche ce qu'on voit

- Signalé par son cousin. Comparés aux modèles dessinés, 465 objets : la collision de **tous** les pylônes montait jusqu'au ciel (on butait dans le vide en passant au-dessus), celle du matelas aussi (30 cm de trop au-delà de 2,2 m). Les vieux pylônes penchés avaient une boîte droite (mur invisible d'un côté, traversé de l'autre). Au snowpark, arceaux d'entrée et panneaux des lignes étaient de gros cylindres sans fin, et l'on traversait les deux poteaux des panneaux.
- Maintenant : fût rond qui s'amincit et s'arrête à son sommet (`Station.futs`), matelas jusqu'à 2,2 m, vieux pylône et arceaux par tranches, panneaux avec leurs deux poteaux.
- Contrôle neuf `pylones` (avec un écran) : 664 écarts avant, 3 après (vieux siège suspendu à 6 m de haut). `chutes --sorte=pylones,gares`, `parc`, `parc_vols`, `sortie`, `telesiege quai`, `monde` : pas de régression vue (`chutes` et `telesiege` comparés avant/après).
- Laissé exprès : la tête du pylône (bras et galets, tout en haut) n'arrête pas, sinon on ne pourrait plus passer d'un câble à l'autre. Endroit précis vu par le cousin : pas connu.

## 2026-12-31 · 0.6.4 · Le backflip part à chaque appui sur S

- Signalé : « parfois j'appuie sur S et le backflip ne se lance pas ». Ce n'était pas son clavier. Trois cas mesurés sur 212 sauts : S appuyé un peu avant de quitter le sol (0 salto lancé), S appuyé pendant que Z est encore tenu (rien tant que Z n'est pas lâché, et parfois un salto avant non voulu, avec chute), appui très bref (rien, ou un salto commencé puis annulé).
- Maintenant : ↓ compte jusqu'à 0,3 s avant le décollage d'un saut préparé (0,1 s pour ↑ et sans Espace) ; la dernière touche appuyée l'emporte (`_salto_axis` dans `main.gd`) ; un appui bref fait le tour entier si le saut dure au moins une seconde environ. Z ou S tenus depuis longtemps ne lancent toujours rien.
- Contrôles : `salto_touche` (nouveau) 208 à 212 sur 212 partout, 0 chute ; `figures_cables`, `melange`, `defauts`, `elan_vrai` comme avant. Reste : sur un tout petit saut, le salto est toujours refusé, faute de temps.

## 2026-12-31 · 0.6.3 · Les traces de ski gardées ne s'effacent plus

- Signalé : les traces des parties passées s'estompent sans raison. Trois causes, mesurées sur les vraies traces du relais (277 km) : la qualité retirait les plus vieilles (36 % en Légère, 66 % en Très légère) ; sur piste, dès que deux passages plus récents avaient pris la même allée de 8 m, l'ancien disparaissait, secteur par secteur, donc coupé net (41 km sur 113) ; un vieux passage relu sur le relais passait pour neuf et chassait les récents d'un secteur plein.
- Maintenant tout passage gardé se voit en entier dans toutes les qualités ; il ne pâlit que là où d'autres sont exactement dessus. Place chez le joueur : 256 ko par secteur au lieu de 96 ; le relais n'a pas changé. Anciens fichiers gardés, même format. Traces plates découpées en carrés de 80 m.
- `memoire` (deux contrôles de plus, qui échouaient avant), `traces`, `empreintes`, `arbres_absents --charge=1` : 0 défaut ; images avant/après en Légère. Coût en Très légère, rendu logiciel, aux trois endroits les plus tracés du domaine : 5 à 11 % pour toutes les traces, contre 1 à 2 % avant. Pas mesuré sur une vraie carte.

## 2026-12-31 · 0.6.2 · L'anglais devient une option, français au départ

- Demandé : « tu peux pas juste mettre l'anglais en option dans les paramètres ? ». Réglages → Image → « Langue / Language » : Français (au départ, aussi pour ceux qui ont eu la 0.6.0 en anglais) ou English. Le changement est immédiat, plan compris, et gardé d'une partie à l'autre.
- L'élan s'appelle « Flow » aussi en français, puisqu'il a choisi ce nom. Les mots « d'élan » du carnet ont suivi.
- Contrôles à 0 défaut : `anglais` (essaie la vraie ligne du menu et le plan dans les deux sens), `menu` dans les deux langues, `fete`, `sans_fin`. Vu en images : accueil et réglages dans les deux langues. Pas essayé sous Windows.
- Le lanceur reste en français.

## 2026-12-31 · 0.6.1 · R ramène au départ choisi, même après avoir croisé une piste

- Signalé : départ choisi plus haut, on arrive sur une piste, R téléportait en haut de cette piste. Cause : franchir sa ligne de chrono la faisait passer avant le départ choisi, et le remplaçait pour de bon.
- Maintenant R ramène au départ choisi, en course, en chute et juste après l'arrivée. Il refait la piste seulement si on l'a choisie sur le plan, ou si le départ choisi est plus bas (monté assis en télésiège). « R : recommencer » ne s'affiche à l'arrivée que dans ces cas (`_refait` dans `main.gd`).
- Contrôles à 0 défaut : `retour` (nouveau, 4 défauts avant), `etats`, `chrono_ami`, `anglais`.

## 2026-12-31 · 0.6.0 · Le jeu en anglais, et l'élan devient « Flow »

- Demandé : « traduit tout le jeu en anglais (sauf le nom des pistes et des télésièges) », et un autre nom pour l'élan : il a choisi **Flow**. Menus, réglages, figures, exploits, rangs, messages, chutes, plan, panneaux et vitrines sont traduits ; heures et nombres aussi (16:45, 12,500, 1.8 km).
- Comment : les textes restent en français dans le code et sont traduits à l'affichage (`langue.gd`, 936 lignes dans `anglais.gd`) ; sauvegardes, réglages et échanges entre amis ne changent pas. Un ami en ancienne version continue de lire en français.
- Contrôles à 0 défaut : `anglais` (nouveau), `menu` et `fete` dans les deux langues, `sans_fin`, `chrono_ami`, `nouveau`, `sauvegardes`, `essayage`. Vu en images : menus, jeu, plan. Pas essayé sous Windows.
- Reste : le lanceur en anglais n'est pas publié (voir `CLAUDE.md`) ; français en option s'il le veut ; « TS » et « TK » sur le plan sont gardés.

## 2026-12-31 · 0.5.9 · Gros rochers entiers, dans toutes les qualités

- Signalé sur image : des rochers « traversés », en éclats noirs au ras de la neige. Cause : dans `roches.bin`, un des quatre modèles de gros rocher était à l'envers (`recalc_face_normals` de Blender) de tout près jusqu'à 200 m ; la carte jetait son devant. Vieux défaut, visible en Légère, Moyenne, Haute et Ultra. Refait seul, les sept autres modèles sont identiques, les collisions aussi.
- Ultra : la règle qui couvrait de neige les faces parallèles à la pente, ajoutée pour cacher ce défaut, est réduite. Neige du pied déroulée le long de la face : moins de stries verticales (il en reste un peu).
- `make_roches.py` vérifie maintenant le sens de chaque massif, et le contrôle `roches` le signale (essayé sur l'ancien fichier : il le voit). `roches` bon, `tri_rochers`, `ultra`, `vol_qualite` à 0 défaut ; `pose_roche` : 8 arrêts nets, comme avant. Fluidité pas remesurée.

## 2026-12-31 · 0.5.8 · Des rangs jusqu'à 100 millions de points

- Demandé : des rangs après « Légende des Arcs », « jusqu'à 100 m points ». Dix de plus : Légende de Tarentaise (4 millions), de Savoie, des Alpes, Aiguille Rouge, Mont Pourri, Grande Casse, Mont Blanc, Everest, Yéti, Mythe des neiges (100 millions). Les anciens et les tenues ne changent pas ; les points montent encore après le dernier.
- Contrôles à 0 défaut : `sans_fin` (tous les rangs), `menu`, `collection`. Noms à valider par lui.

## 2026-12-31 · 0.5.7 · Corks de cinq à huit saltos, et plus jamais de limite

- Demandé : « ajoute jusqu'à 8 », puis « pas de limite atteignable ». Quintuple, Sextuple, Septuple et Octuple Cork au carnet (115 figures), avec leur vrai nom à l'écran (tout s'appelait « Quintuple » à partir de cinq). Au-delà, le nom continue (Nonuple, Décuple, 11x…) et le carnet ouvre toujours la suivante, aussi pour les rotations et les saltos simples. Ni la glisse ni les points ne changent.
- Posés par le robot (`figures_geantes`) : cinq et six saltos sans élan, sept à partir de + 90 %, huit de + 120 %, neuf de + 190 %, sur les plus grandes falaises seulement. Dix : jamais posé jusqu'à + 190 %. Jamais essayé par un vrai joueur.
- Contrôles à 0 défaut : `sans_fin` (nouveau), `fete`, `collection`, `menu`, `sauvegardes`. Reste : le dernier rang, « Légende des Arcs » (2 500 000 points), est encore un plafond ; proposé.
## 2026-12-31 · 0.5.6 · Grand ciel bleu partout, soleil sans pastille, neige sans grandes lignes

- D'après sa capture (rendu léger). **Soleil** : en rendu simplifié aucune couleur ne dépasse 2, le disque y plafonnait en pastille grise et plate, étirée au bord de l'écran ; l'éclat monte maintenant sans bord (`sky.gdshader`, toutes les qualités sauf Haute et Ultra, qui avaient déjà le leur).
- **Nuages** : trois dix-huitièmes des cumulus au plus, voiles d'altitude réduits de moitié, moutons retirés, dans toutes les qualités (`nues` dans `Mood.M`) ; « Il vient de neiger » inchangé, Ultra identique.
- **Neige détaillée sur Non** (et Très légère) : les pans de 8 m s'effacent aux trois quarts à moins de 50 m et reviennent jusqu'à 260 m (`terrain.gdshader`, version LEGER).
- Contrôles : `vol_qualite`, `ultra`, `jour` à 0 défaut ; images avant/après en Légère, rendu simplifié. Coût non mesuré : aucun calcul lourd ajouté. Haute non regardée en image.

## 2026-12-31 · 0.5.5 · L'élan d'une grosse figure arrive en deux secondes

- Choisi par l'utilisateur. Avant, 10 points par seconde : huit secondes pour + 75 %. Maintenant tout est là en deux secondes, quel que soit le total (`ELAN_VIENT`, `_elan_v`). Les petits gains (moins de 20 % d'un coup) arrivaient déjà plus vite : rien ne change pour eux.
- Mesuré : `elan_vrai`, + 38 % après une seconde et + 75 % après deux, sur piste et en poudreuse. `sauts_payants` sur quatre pistes : temps identiques avant et après, les robots ne font que de petites figures ; médailles inchangées. Le gain de temps d'un gros enchaînement n'est pas mesuré.
- Contrôles à 0 défaut : `fete`, `gain`, `figures_cables`, `melange`.

## 2026-12-31 · 0.5.4 : Ultra, neige des gros rochers et pénombre (installé avec son accord sur images)

- Gros rochers : plus de plaques blanches ni de « ballons » de neige ; le manteau est arrondi (`Rocks._manteau`), troué sur les faces trop raides pour montrer la vraie roche, et son pied s'évase dans la pente. Même grain et mêmes ombres que la neige du sol.
- Défaut de la 0.5.1 corrigé : bande sombre en haut de l'écran sur pente très raide (SSAO). La pénombre sous les arbres est calculée d'avance (`make_ombrage.py`, `ombrage.png`).
- Vérifié : `ultra` (étendu), `roches`, `cailloux`, `pose_roche`, `tri_rochers`, `menu`, `etats`, `masquage`, `souple`, `arbres`, `feuillage`, `vol_qualite`, `melange`. Dessin 14 à 19 % moins cher que la 0.5.1 (rendu logiciel, pas une vraie carte).
- Reste : sur les faces très raides, on touche encore l'ancien manteau, jusqu'à 40 cm avant la roche qu'on voit. Attendre son avis en jeu et sa fluidité sur son gros PC. Sa capture de 17 h 19 (« je voyais pas trop la diff ») était en rendu léger, pas en Ultra.

## 2026-12-31 · 0.5.3 · La jauge d'élan dit le vrai gain du moment

- Sa question, à 35 km/h avec « + 75 % » affiché : « t'es sûr que je vais 75 % plus vite ? ». Mesuré (`elan_vrai`, pente régulière) : oui, mais pas tout de suite. L'élan vient de 10 points par seconde, donc + 10 % au bout d'une seconde, + 40 % après quatre, + 75 % après huit. La jauge, elle, sautait au total dès la réception.
- La jauge suit maintenant `elan_k`, ce qui s'applique vraiment : elle monte avec la vitesse et redescend avec elle, au lieu de disparaître quand il reste du gain. La glisse, les temps et les médailles ne changent pas.
- Contrôles à 0 défaut : `fete` (jauge ajoutée), `rejeu`, `gain`, `etats`. Proposé, attendre sa réponse : un élan qui arrive en deux secondes environ.

## 2026-12-31 · 0.5.2 · Le test de fluidité dit « Ultra »

- Signalé : qualité Ultra choisie, le test de fluidité écrivait « Haute ». Seul le nom était faux (niveau ramené à 3 avant d'être écrit, `_apply_options`) : Ultra était bien allumée en rendu complet.
- En rendu simplifié (puce intégrée, Powder lancé en Légère), Ultra ne s'allume qu'au lancement suivant : le test dit alors « Haute (Ultra : ferme Powder et relance-le) ». Contrôles : `ultra` (nom ajouté), `etats`.

## 2026-12-31 · 0.5.1 : Ultra, quatrième essai, « comme dans la vraie vie » (installé avec son accord)

- Ultra seulement : ombres nettes en forme de sapin, ciel en un seul dégradé, pénombre sous les branches (`creux`), neige des branches en paquets, aiguilles plus vertes, troncs plantés dans la neige sans monticule, ombre moins bleue, traces sur piste moins bleues, hors-piste ondulé. Détails et pièges : `memoire/ultra.md`.
- Contrôles à 0 défaut : `ultra`, `menu`, `souple`, `arbres`, `masquage`, `etats`, `feuillage`, `melange`, `vol_qualite`. Peinture en rendu logiciel face à la 0.5.0 : piste + 1 à 3 %, forêt + 10 % environ. Jamais mesuré sur une vraie carte : attendre son « Tester la fluidité » (but 90 images/s).
- Reste : calottes de neige plates et congère lisse des gros massifs, neige des pins cembro de tout près.

## 2026-12-31 · 0.5.0 : nouvel Ultra, avec les rochers en couches

- Réunit les entrées ci-dessous (trois essais d'Ultra, roche en couches, cailloux, herbe givrée), acceptées par l'utilisateur ; « continue à travailler dessus ».
- **Toutes les qualités** : sapins jusqu'à un quart plus hauts. Prix en forêt, rendu logiciel, face à la 0.4.1 : rien de net en Très légère, environ 10 % en Légère (une seule mesure). À surveiller sur l'Aspire.
- Contrôles à 0 défaut après réunion : `ultra`, `vol_qualite`, `feuillage`.

## 2026-12-31 · Ultra, troisième essai : détail de près, damage net, ciel bleu (installé avec son accord)

- Son avis sur le deuxième : une piste bien damée est plus agréable, ciel bleu, encore plus de détail. Fait : rayures plus nettes, neige remuée hors-piste seulement, un petit nuage au plus, ciel profond ; aiguilles une par une (`make_aiguilles.py`), écorce visible, neige bosselée sur les troncs, grain de la neige (`make_grain.py`). Images envoyées ; sapins de près : « c'est mieux ». Accepté : « vas-y met l'ultra ».
- Réuni avec la 0.4.1 et la roche d'Ultra (`air_frais()` gardé partout). Peinture face à l'Ultra en ligne (rendu logiciel) : piste 1 585 → 1 299 ms, forêt 7 167 → 4 745 ms. Jamais mesuré sur une vraie carte.
- Piège : `cout_leger.gd --qualite=3` mesure **Haute** ; pour Ultra, ajouter `--ultra=ombres,arbres,teinte,oeil,sol,gerbe,lumiere`.
- Forêt plus serrée autour de Rhodos (`--serre=-950,3530,420,5.6`, essai seulement) : + 45 % de calcul sur la piste, + 75 % sous les arbres, sous-bois presque infranchissable. Déconseillé.

## 2026-12-31 · Ultra, deuxième essai : ciel, lumière, neige de piste (installé avec son accord)

- Le premier essai ne se voyait pas assez (son avis). Comparé à ses photos : vrais nuages et bleu moins sombre, contraste baissé (1,19 → 1,06), piste remuée par plaques jusqu'au loin, aiguilles plus claires, arbres lointains de la même couleur que les proches.
- Peinture en rendu logiciel, face à l'Ultra en ligne avant ce chantier : piste 1 789 → 1 457 ms, forêt 7 599 → 4 323 ms (une partie du gain de la piste vient du fil Moyenne et Légère). **Jamais mesuré sur une vraie carte.**
- 0 défaut : `arbres`, `feuillage`, `ultra`, `souple`, `masquage`, `menu`, `etats`, `melange`, `arbres_absents`, `vol_qualite`. Reste : forêt trop clairsemée à côté de ses photos (vrais arbres à ajouter, donc parcours et médailles : à décider avec lui).

## 2026-12-31 · Ultra : sapins, neige brassée, ombres (installé avec son accord)

- **Sapins** plus grands dans toutes les qualités (médiane 19 → 24 m), modèles d'Ultra refaits à quatre distances, neige qui suit les aiguilles, mélèzes givrés. **Neige brassée** en mottes (`paquets.png`). **Gerbe** bleutée à l'ombre.
- **Ombres** : les grandes formes anguleuses venaient d'un réglage de Godot (`pancake`), corrigé.
- Coût de peinture en forêt, rendu logiciel : Ultra 7 105 → 4 089 ms (- 42 %), Haute + 7 % (sapins plus grands), Très légère inchangée. **Jamais mesuré sur une vraie carte.**
- 0 défaut : `arbres`, `feuillage`, `masquage`, `arbres_absents`, `ultra`, `vol_qualite`, `menu`, `etats`, `souple`, `melange` ; `camera_foret` : comme avant. Restent 60 sapins qui touchent un câble (54 avant), et un sous-bois plus uniformément à l'ombre.
## 2026-12-31 · Changer de qualité ne fige plus Powder ; Légère nette d'office sur l'Aspire
## 2026-12-31 · Ultra : roche en couches, cailloux et herbe givrée

- Accepté sur images. En Ultra seulement : la roche est en bancs, avec la neige dans les marches et des teintes grises, vertes et rouille ; petits cailloux et herbe givrée sur les falaises et les pentes très raides, presque rien ailleurs, rien sur les pistes. Ils ne gênent pas les skis.
- La neige déchirée au bord des gros rochers se voit bien moins (Ultra), sans avoir tout à fait disparu.
- Contrôles à 0 défaut : `ultra` (retour en Haute exact), `vol_qualite`, `etats`, `menu`, `masquage`, `tri_rochers`, `roches`, `cailloux`. Coût devant une paroi, en rendu logiciel : environ 6 % de plus (mesure bruitée), triangles + 42 %, ombres + 8 %. **Rien mesuré sur une vraie carte graphique.**

## 2026-12-31 · 0.4.1 · Légère : la netteté remonte (Aspire)

- **Aspire en 0.3.3**, Légère : Cachette 68 images/s, poudreuse 50, forêt 62, forêt dense 67, station 73, mais 3D bloquée à 60 % avec 13 à 19 ms de carte. Explication la plus probable : la netteté était jugée sur la durée de l'image, donc un à-coup la faisait tomber au plancher, où elle restait une minute.
- Elle est jugée sur le temps de la carte et va droit à la valeur prévue (`Aisance._nettete`, `_nette`). Contrôles à 0 défaut : `souple` (à-coups ajoutés), `menu`, `etats`, `fige`. **À confirmer sur l'Aspire.**

## 2026-12-31 · 0.4.0 : nouveaux menus (dessin D)

- Choisi sur maquettes (A onglets, B deux colonnes, C en bas, D mélange). **Réglages** en cinq onglets : Image, Montagne, Skieur, Conduite et son, Touches ; chaque réglage est expliqué en bas, flèches alignées, montagne nette à droite pour voir l'effet. « Rester fluide » et « FSR 2 » sont passés des choix détaillés à l'onglet Image.
- **Carnet** en trois onglets : Le domaine, Figures, Exploits. Figures écrites bien plus gros, familles et avancement toujours visibles, liste qui défile.
- Accueil et pause : voile plus sombre à gauche, montagne nette ; les touches ont leur page (aussi ouverte depuis la pause). Tab, ou LB et RB, change d'onglet ; Échap revient sur la ligne d'où l'on venait.
- Contrôles à 0 défaut : `menu` (onglets, manette et listes ajoutés), `essayage`, `amis`, `regard`, `hasard`, `sauvegardes`. Images en 16/9 et 16/10. **Pas essayé avec une vraie manette ni sur une vraie carte graphique.**
## 2026-12-31 · 0.3.3 · Changer de qualité ne fige plus Powder ; Légère nette d'office sur l'Aspire

- **« Powder ne répond pas »** (deux fois sur l'Aspire, en passant en Moyenne, 0.3.1) : reproduit. La carte prépare 80 à 160 programmes neufs dans la même image. `prepare.gd` cache la montagne et la remontre sorte par sorte, une image à la fois, avec « Préparation de l'image … % ». Rendu logiciel, sans cache : blocage le plus long 62 s avant (Légère), 5 à 9 s après ; la durée totale ne baisse pas. L'image finale est identique au pixel près. **Pas mesuré sur l'Aspire.** Le lancement du jeu n'est pas concerné.
- **Aspire en 0.3.1**, Légère (3D à 57 %) : Cachette 62 images/s, poudreuse 54, forêt 66, forêt dense 73, station 78. Moyenne (3D à 50 %, palier 4 / 4) : 49, 38, 40, 47, 50. La correction de la 0.3.1 n'agissait pas : choisir « Légère » remet la résolution « Basse ».
- Légère sur une puce intégrée : résolution « Automatique » d'office, la plus nette qui tienne 45 images/s (`Aisance._nettete`, de 60 à 100 % de l'écran). Très légère et les PC à carte graphique ne changent pas. Moyenne reste floue sur l'Aspire : elle est trop lourde pour lui.
- Contrôles à 0 défaut : `fige` (nouveau), `souple` (cinq puces ajoutées), `menu`, `etats`, `vol_qualite`, `ultra`, `masquage`.

## 2026-12-31 · 0.3.2 : nouveaux virages, et « Il vient de neiger »

- **Virages** (« vas-y, mets les virages, on les retravaillera plus tard ») : d'après sa vidéo, jambes bien penchées, buste presque droit, redressement entre deux virages, mains devant ; bâtons calculés pour raser la neige sans entrer dans la chaussure. Affichage seulement.
- **« Il vient de neiger »**, choix de plus dans les lumières : ciel couvert, flocons, nuages accrochés aux pentes, neige fraîche sur les pistes, arbres chargés dans toutes les qualités, neige qui tombe des branches frôlées. Glisse et chronos identiques.
- Coût (rendu logiciel) : rien de mesurable en Très légère, 1 à 2 % en Haute ; pas mesuré en Ultra. Contrôles à 0 défaut : `jour`, `vol_qualite`, `menu`, `etats`, `melange`, `ultra`, `batons`.
- Reste : virages très rapides, le haut d'un bâton frôle le menton un instant, et le coude a un peu plus d'à-coups qu'avant (22 % contre 19). **Rien vu sur une vraie carte graphique.**

## 2026-12-31 · 0.3.1 · Résolution Automatique : bien plus nette sur l'Aspire

- **Test à refaire** : le texte reçu n'a pas la mention « Powder x.y.z » (présente depuis la 0.2.4), il vient donc d'une copie ancienne ou lancée sans Powder.exe ; les chiffres ci-dessous ne valent pas pour la 0.3.x.
- Test reçu de l'Aspire (Légère, Résolution Automatique) : Cachette 85 images/s (au pire 51), poudreuse 66 (46), forêt 65 (38), forêt dense 81 (53), station 87 (47) ; carte 10,6 à 14,3 ms, mais 3D à 40 % : image floue, et l'utilisateur ne supporte pas une image floue.
- Sur cette puce les pixels ne coûtent presque rien (native 10,2 ms, agrandie 6,5). `Aisance.legers()` le reconnaît : la montagne est alors native tant qu'elle tient 42 images/s, au lieu de viser 60. Prévu, pas mesuré : 56 images/s en poudreuse et en forêt, environ 75 ailleurs. Les PC où les pixels coûtent cher ne changent pas de règle.
- Test de fluidité : la netteté pouvait baisser mais jamais remonter (synchro coupée), corrigé.
- Contrôles à 0 défaut : `souple` (trois cas Aspire ajoutés), `facons`, `etats`, `menu`, `vol_qualite`. **À confirmer sur l'Aspire.**

## 2026-12-31 · 0.3.0 : les bosses refaites, leur forme et la façon de les skier

- **Forme** : un champ continu au lieu de blocs posés sur du plat : rangées en quinconce, sommets ronds, creux qui serpentent, dos raide côté aval ; neige brassée et creux ombrés, plus lisibles à l'ombre. Seize pistes, dont **Refuge** (nouvelle) ; à **Tuffes** la bande lisse du bord a disparu.
- **Skieur** : d'après deux leçons filmées : buste droit vers la vallée, mains devant, genoux qui montent au sommet, jambes tendues dans le creux.
- **Mesuré** (`bosses_droit`, avant puis après) : tout schuss, on tombe toujours ou l'on est plus lent presque partout ; en virages à 60, 15 chutes avant, 4 après, et souvent plus vite. `AVALE` 2,8 → 2,5.
- **Médailles** : seize pistes à bosses recalculées ; itinéraires : or 6 % plus dur, bronze inchangé. Un record battu sur Refuge avant les bosses restera hors d'atteinte.
- Livré avec : ombres de Moyenne et Légère (entrée à part).
- Contrôles : `corps`, `batons`, `fouet`, `vol_qualite`, `sol`, `trous`, `deborde`, `camera_bosses`. **Rien vu sur une vraie carte graphique** ; à Fond Blanc, le schuss passe encore sans chute, mais il est plus lent. Les amis et les skieurs du domaine gardent l'ancienne pose.
## 2026-12-31 · Moyenne et Légère : des ombres bien plus légères

- Moyenne envoyait plus de triangles à la carte que Haute, surtout pour les ombres. L'ombre des arbres vient maintenant de silhouettes simples (`Forest.ombres`), celle des porte-skis, lampadaires, jeunes sapins, sièges et cabines aussi (`Station._double`, toutes qualités).
- Sapins les plus détaillés jusqu'à 20 m au lieu de 24, moyens jusqu'à 52 m au lieu de 60 (Moyenne) ; neige vive à grosses mailles en Moyenne et Légère.
- Triangles d'ombre par image, avant et après. Moyenne : piste 927 → 572 k, poudreuse 947 → 634, forêt 1 289 → 620, station 1 018 → 539. Légère : 280 → 169, 236 → 182, 557 → 269, 503 → 257. Peinture en rendu logiciel : 2 à 11 % de moins en Moyenne, 0 à 10 % en Légère. **Rien mesuré sur une vraie carte graphique.**
- Reflets et lueur coûtent cher aussi, mais sans eux casque et skis perdent leur éclat : gardés.
- Images avant et après comparées dans les deux qualités (quatre lieux). Contrôles à 0 défaut : `vol_qualite`, `etats`, `masquage`, `arbres`, `feuillage`, `souple`, `ultra`, `empreintes`, `arbres_absents`, `menu`, `siege_deux`, `melange`, `rejeu` ; `gares` signale les trois mêmes points qu'avant ; `telesiege` et `toits` passés sans comparaison avec l'ancienne version.

## 2026-12-31 · 0.2.11 : première partie du programme de jeudi

- **Chrono** : hors des bosses, déborder ne l'arrête plus (contrôle `deborde` : avant, l'Aiguille Rouge s'arrêtait à cause des 3 s à côté). Longer un champ de bosses l'arrête toujours.
- **Réglages** : le chargement se fait une seule fois, quand on s'arrête sur une valeur ; flèches B choisies sur images. **Sapins** : chaque essence a la qualité de « Variés ». **Masques** tous libres.
- **Trait dans la neige** : reproduit (limite entre deux pans de neige) et corrigé, comparé avant/après ; petit relief et cristaux s'effacent plus loin.
- **Élan** × 1,25 pour la vitesse, hauteur des sauts inchangée. Robots : une figure posée fait gagner 0,25 s environ, un saut nu perd 0,05 s.
- **Ami invisible** : pas reproduit ; bouton « Je ne vois pas mon ami », qui refait son corps et copie son état.
- Contrôles à 0 défaut : `menu`, `sauvegardes`, `rejeu`, `gain`, `amis`, `memoire`, `vol_qualite`, `ami_visible`. **Rien vu sur une vraie carte graphique** ; coût des sapins choisis pas mesuré.

## 2026-12-28 · 0.2.10 : sapins de loin enneigés, le changement d'allure se voit beaucoup moins

- Accord de l'utilisateur. Là où un sapin « de loin » laisse la place au sapin détaillé (100 m en Très légère, 62 m si le PC peine), il porte maintenant la même quantité de neige, et le mélèze est plus fin. Cette neige se raréfie sur les 260 m suivants : la forêt du fond reste sombre.
- Mesuré sur le même bois dessiné des deux façons : écart de clarté 0,066 avant, 0,009 après ; même surface couverte (à 1 % près). Coût : aucun écart mesurable en rendu logiciel, mêmes triangles, mêmes appels.
- Touche aussi Légère et Moyenne (mêmes modèles, relève à 150 et 200 m) ; Haute et Ultra ont leurs propres arbres, inchangés. Places des arbres inchangées.
- Contrôles : `arbres`, `masquage --qualite=0`, `arbres_absents`, `nouveau`, 0 défaut ; images rendues en Très légère, Légère et Moyenne. Le contour reste plus plein de loin que de près : on peut encore le deviner. **Pas vu sur un vrai PC lent, ni en mouvement.**

## 2026-12-28 · 0.2.9 : chrono de l'ami regardé, arbres qui n'apparaissent plus en retard

- **Chrono de la personne qu'on regarde** : piste, temps, chutes, médaille à l'arrivée, à la place du nôtre (message `CHRONO` ; les deux joueurs doivent avoir la 0.2.9, l'hôte aussi). Contrôle `chrono_ami`, 0 défaut, avec trois joueurs.
- **Arbres qui apparaissaient trop près** : le calcul qui cache ce qui est derrière la montagne attendait derrière celui des traces de neige sur un PC à 4 cœurs, 0,6 à 2,6 s au lieu de 0,04. Sur 97 pistes à 145 km/h : 0 arbre manquant sans retard, 83 avec 1,4 s (au plus près 92 m), 255 avec 2,6 s (71 m), surtout après une cassure. Calcul rendu prioritaire, et tout ce qui est proche se montre s'il tarde. Mesuré avec la même charge : 0,04 s, au pire 0,08.
- Vérifié à l'image (rendu simplifié, à pleine vitesse) : 0 arbre absent sur 2 800. **Pas mesuré sur un vrai PC lent.**
- Reste : en Très légère, les sapins changent d'allure d'un coup à 100 m (62 m si le PC peine), cônes sombres puis sapins enneigés. Proposé à l'utilisateur, pas touché.

## 2026-12-28 · 0.2.8 : élan sans limite, raccourcis, rochers au bord des pistes, ami tombé

- **Limite d'élan retirée pour de bon** (« changement définitif ») : réglage supprimé, temps et records comptent toujours. Jauge pleine à 30 %, le chiffre continue.
- **Médailles** : robot qui fait une figure à chaque belle occasion sur les 152 parcours (`humain figures` et `chaine`) ; même en imaginant la plus grosse figure tenable à chaque saut, l'élan reste sous 10 % sur les parcours chronométrés. La limite n'y servait donc pas : médailles inchangées, sauf **pistes à bosses**, où l'argent passe à or + 12 % et le bronze à or + 32 % (Rouelles : 124 et 146 s au lieu de 120 et 131 ; retour de son ami).
- **Raccourci** (son ami longeait Rouelles dans la poudreuse) : sur une piste, plus de 3 s à côté arrêtent le chrono, après un « Reviens sur la piste ». La réserve ne revient que lentement. Forêt et itinéraires : rien ne change. Contrôle `raccourci`.
- **Rochers** : 98 % de ceux à moins de 6 m du bord des pistes retirés, 86 % de 6 à 15 m, 46 % de 15 à 30 m, rien au-delà (`tools/degage_pistes.py`).
- **Ami tombé enterré jusqu'aux épaules** chez celui qui le regarde (photo) : le corps est couché 24 cm plus bas dans le creux qu'il fait, et ce creux n'existait que chez lui. La pose part maintenant posée sur la neige, et en spectateur la neige se creuse sous l'ami. Contrôle `ami_tombe`.
- Son ami trouve que certaines choses « passent » à tort dans Rouelles : rien changé à la glisse, il faut un exemple précis.

## 2026-12-28 · 0.2.7 : « Limite d'élan » de nouveau visible

- Sur un écran 16/9, la page Réglages dépassait de 48 points en bas : « Limite d'élan » était hors de l'écran (photo de l'utilisateur). « Conduite » passe dans la colonne de droite, « Montagne et son » à gauche.
- `tests/menu.gd` ne le voyait pas (fenêtre d'essai trop haute) : il se fait maintenant en 1920 × 1080, et signale bien l'ancienne page. `menu`, `essayage` : 0 défaut.

## 2026-12-28 · 0.2.6 : bosses sur Lanches, et le skieur visible dans les réglages

- **Lanches** : non damée en vrai (plan des pistes envoyé par l'utilisateur, « Natur' »), elle était lisse dans le jeu. Champ de bosses d'un bord à l'autre, grosses puis hautes, interrompu aux trois vagues et au croisement. La carte nomme « Dou de l'Homme » un second tracé du haut de la piste : traité comme Lanches. Médailles : 77,8 / 84,0 / 91,8 s (47,3 / 51,1 / 55,8 avant). Robot au clavier : 80,2 s sans chute, une à deux chutes sinon, à l'entrée des bosses à pleine vitesse.
- **Réglages → « Tenue et matériel »** (demandé) : page à part, le skieur debout à droite, qui montre aussitôt chaque choix et se tourne selon la ligne (casque et masque de près, sac de dos). `essayage.gd`.
- Aspire, « 50 images/s » en Très légère modifiée : résolution Native, FSR 2 Équilibré, et sans doute le rendu complet gardé depuis Haute (choisi au lancement). Rien changé dans le jeu.
- Contrôles à 0 défaut : `essayage` (nouveau, 8 situations), `menu`, `etats`, `melange`, `rejeu`, `foule`.

## 2026-12-28 · 0.2.5 : forêt allégée sur l'Aspire, et un test de fluidité sans chute

- **Test détaillé de l'Aspire** (0.2.4, avec FSR 2, 3D à 43 %, forêt 58,9 ms, poudreuse 50,1 ms) : remettre la « forme à part » ferait gagner 16,6 ms en forêt et 4,7 en poudreuse : c'était le prix de la correction du sol noir. Ensuite : ombres 13,6 | 9,7, sapins 20,6 | 4,4, sol 8,6 | 8,2, rochers 2,6 | 6,4. FSR 2 ne lui apporte rien : moins de points calculés et pourtant plus lent qu'en résolution basse sans lui.
- **La neige seule est peinte à part, une seule fois** (`Terrain.apart`) ; tout le reste retrouve ses deux passages. Puce intégrée sans FSR 2 seulement, rien ne change ailleurs. Images comparées : identiques. **Gain et absence de sol noir à confirmer sur l'Aspire.**
- **Test de fluidité** : le skieur fonçait dans les sapins de « Forêt » et les rochers de « Poudreuse » (environ deux chutes par test), ce qui faussait la mesure. Il les contourne. Chiffres de ces deux lieux pas tout à fait comparables à ceux d'avant. Chute « bizarre » signalée en forêt dense : jamais obtenue là (390 essais, et 21 tests entiers) ; sans doute celle de « Forêt », juste avant. Son allure n'a pas été revue en images.
- Contrôles à 0 défaut : `test_fluidite` (nouveau, 75 descentes), `contours_puce` (complété), `vol_qualite`, `empreintes`, `melange`, `trous`, `masquage`, `etats`, `menu`, `souple`, `chutes` sapins (561 chutes), `articulations` (0,22 défaut par chute).

## 2026-12-28 · 0.2.4 : contours légers aussi en résolution basse (Aspire)

- Test de l'Aspire en Haute, résolution basse (3D à 52 %), version non dite : Cachette 25 images/s, poudreuse 19, forêt 16 (carte 60 ms), forêt dense 21, station 29. Le filtre léger de la 0.2.2 n'agissait pas : « Rester fluide » se tait quand la résolution est « Basse ». Il agit maintenant aussi dans ce cas (`_contours` dans `main.gd`), sauf contours choisis par le joueur.
- Forêt un peu plus lente qu'avant (19 puis 16) : peut-être le prix du passage unique de la 0.2.1. Le test détaillé le mesure maintenant (« Forme à part »). Les deux tests disent la version de Powder et les choix changés.
- Contrôles à 0 défaut : `contours_puce` (nouveau, `--forme=0` et `1`), `menu`, `souple`, `etats`, `vol_qualite`, `melange`, `nouveau`. Image pas comparée à 52 % (elle l'a été à 59 %).
- **Mesuré sur l'Aspire avec la 0.2.4**, mêmes réglages : Cachette 39 images/s (25 avant), poudreuse 24 (19), forêt 20 (16), forêt dense 26 (21), station 40 (29). But de 40 atteint sur piste et en station ; reste la carte en poudreuse (40 ms) et en forêt (48 ms) : sol noir : il ne l'a plus revu ; attendre le test détaillé avant de toucher aux ombres, aux rochers ou à la « forme à part ».

## 2026-12-28 · 0.2.3 : le jeu dit quand une nouvelle version est sortie

- Regardé au démarrage puis tous les quarts d'heure (200 octets, sur un autre fil) : « 0.2.4 disponible, relance Powder » à côté du numéro dans le menu, et une seule fois en skiant, cinq secondes près de la petite carte, jamais en slalom ni en l'air. Rien sans Internet. Les versions d'avant la 0.2.3 ne peuvent pas l'afficher.
- Contrôles à 0 défaut : `nouveau` (nouveau, avec un petit serveur local), `menu`, `etats`, `melange`. Pas encore vu avec une vraie version suivante.

## 2026-12-28 · 0.2.2 : Haute plus légère sur l'Aspire

- D'après son test détaillé, sur une puce intégrée seulement : quand « Rester fluide » s'est déclenché, le lissage 4X des contours (14 à 16 ms sur 55) laisse la place au filtre d'écran, sauf si le joueur a choisi ses contours ; le carré de neige qui se creuse (8 ms) a trois fois moins de sommets. Images comparées en 1920×1200 : presque identiques.
- Contrôles à 0 défaut : `souple`, `vol_qualite`, `etats`, `menu`, `empreintes`. **Gain pas mesuré**, attendre « Tester la fluidité » sur l'Aspire. Ensuite, s'il en faut plus : ombres (10 à 14 ms), rochers et parois en poudreuse (9 ms).

## 2026-12-28 · 0.2.1 : plus de vol au-dessus de la neige, sol noir de l'Aspire

- **« Je vole souvent »** (capture) : défaut de la 0.2.0. En Très légère (ou « Neige détaillée » sur Non), la matière du carré de neige fine ne compilait plus : il disparaissait et laissait un trou d'un mètre autour du skieur. Corrigé ; nouveau contrôle `vol_qualite` (toutes les qualités à la suite), qui retrouve bien la panne sur l'ancienne version.
- **Sol noir**, vraie cause probable, vue image par image dans sa vidéo : Godot dessine d'abord la forme, puis les couleurs ; la puce Adreno X1-45 n'obtient pas la même hauteur les deux fois, et la neige passe derrière sa propre forme. Sur les puces intégrées, un seul passage (`Arbres.un_passage`), sapins au bord franc. Les « Decal » n'étaient sans doute pas la cause. **Pas reproductible ici, à confirmer sur l'Aspire.**
- Contrôles à 0 défaut : `vol_qualite`, `etats`, `arbres`, `melange`. Test détaillé de l'Aspire noté dans `memoire/ultra.md`, pour alléger Haute.

## 2026-12-28 · 0.2.0 : qualité « Ultra »

- **Réglages → Qualité → Ultra**, au-dessus de Haute, pour les grosses cartes ; jamais choisie d'office, rien ne change dans les autres qualités. Réglée sur de vraies photos de ski.
- **Neige** : poudreuse brassée là où des gens sont passés (`brasse.png`), en paquets, avec du volume autour du skieur ; lisse ailleurs. Grande gerbe blanche. **Lumière** : air limpide, ciel profond, ombres claires et bleues, l'œil s'habitue à l'ombre. **Sapins proches** : neige en paquets, troncs et pieds enneigés, ombres plus vraies.
- Trouvé en route : revenir d'Ultra à Haute gardait les ombres d'Ultra (corrigé ; nouveau contrôle `ultra`).
- Contrôles à 0 défaut : `ultra`, `menu`, `etats`, `melange`, `masquage`, `souple`, `arbres`, `empreintes`. **Coût jamais mesuré sur une vraie carte.** Reste : paquets de neige trop lisses le nez dans un sapin ; suite dans `memoire/ultra.md`.

## 2026-12-28 · 0.1.0 : le sol ne clignote plus en noir, FSR 2, numéros de version

- **Sol noir par moments** (vidéo et photo de l'Aspire) : seul le sol qui recevait les « Decal » de Godot (ombre sous les skis, ombre du panache) noircissait. Reproduit à l'identique en abîmant exprès une de ces ombres ; côté jeu, tout était juste (1 500 images), la panne vient donc de Godot ou de la puce. Ces ombres sont maintenant calculées dans la neige (`contact.gdshaderinc`), même allure. **Pas revérifié sur l'Aspire.**
- Trouvés en cherchant : un bloc de sol caché derrière une crête pouvait manquer une image en se déplaçant (`trous` : 91 cas, puis 0) ; quelques calculs de couleur indéfinis sur certaines cartes.
- **FSR 2** : option dans les choix détaillés, Non au départ.
- **Numéros de version** : fichier `VERSION`, 0.1.1 petite mise à jour, 0.2.0 grosse.
- Contrôles à 0 défaut : `trous`, `masquage`, `etats`, `empreintes`, `menu`, `melange`, `amis`, `souple`, `rejeu`.

## 2026-12-28 · Powder.exe qui se met à jour tout seul, et logo

- **`lanceur/`** : un seul fichier à télécharger ; il installe le jeu (240 Mo), puis ne prend que ce qui change (0,35 Mo d'hier à aujourd'hui), choisit le rendu selon le PC et démarre le jeu. Il sait aussi se remplacer lui-même.
- **Logo** : la cime et les deux traces de ski ; icône, fenêtre du lanceur et écran de démarrage. Petit numéro de version en bas du menu.
- Essayé avec la version Linux : première installation, mise à jour, rien de neuf, coupure et reprise, sans Internet, fichier abîmé (refusé), nom d'utilisateur avec accent, remplacement du lanceur, vrai démarrage jusqu'au menu. `menu` et `etats` à 0 défaut. **En ligne** (branche `telechargement`), installation complète depuis GitHub réussie. **Jamais essayé sous Windows.** Publier la suite : `jeu/tools/en_ligne.sh`.

## 2026-12-28 · « Neige détaillée », une option à part

- **Réglages → Choix détaillés → « Neige détaillée »** (Non / Oui), avec n'importe quelle qualité, même Très légère. « Neige et matières » devient « Pierre et façades ».
- Oui d'office en Haute, Moyenne et Légère : ces deux dernières gagnent la belle neige, moins chère que leur ancienne neige intermédiaire, retirée. En Haute, Non n'allège que de 7 % ; en Très légère, Oui double le travail en poudreuse (rendu logiciel).
- Quand « Rester fluide » réduit l'image, le grain de la neige reste plus fin qu'avant.
- Contrôles à 0 défaut : `menu`, `etats`, `souple`, `melange`, `facons` ; images en Haute, Moyenne et Très légère.

## 2026-12-28 · Moins de monde la nuit ; Haute qui reste fluide sur un PC moins puissant

- **Nuit** : 3 ou 4 skieurs à moins de 250 m sur les pistes (15 à 28 le jour), et environ un tiers des gens devant les remontées. Quand la nuit tombe, ceux en trop rentrent un par un, hors de vue.
- **« Rester fluide »** (Réglages → Choix détaillés, Oui au départ, Moyenne et Haute) : si la carte graphique ne tient pas 40 images/s, l'image est calculée un peu plus petite puis agrandie proprement, en quatre paliers ; elle remonte s'il y a de la marge. Au-dessus de 40, rien ne change.
- Essayé et retiré : ombres au filtre plus simple (grain au bord), sapins simplifiés plus tôt (ils changent de forme), pour un gain nul.
- Contrôles à 0 défaut : `foule` de nuit, `souple` (huit PC imaginaires en Haute), `menu`, `etats`, `masquage`, `melange`, `amis`, `passants`, `croisement`. **Pas mesuré sur une vraie carte** : sans carte, en 1080p, le dernier palier enlève 45 % du travail sur piste et 42 % en forêt (20 images/s deviendraient environ 35) ; une vraie carte dira.

## 2026-12-27 · Résolution native en Très légère, quand le PC la tient

- **Automatique** : au premier lancement, le jeu mesure derrière le menu (environ deux secondes) ce que coûtent trois façons de peindre la montagne : native, contours natifs, agrandie (celle d'avant). En skiant, il prend la plus nette qui tient et revient en arrière si ça ralentit.
- **Contours natifs** (nouveau) : couleurs calculées en petit, contours remis à la taille de l'écran. Presque aussi net que la native ; les détails fins de la neige au loin et les petites fenêtres restent plus flous.
- **Réglages → « Résolution »** : « Automatique » et « Native » (toujours la taille de l'écran) remplacent « Très basse » et « Pleine ». Page du test de fluidité resserrée : « Retour » est visible.
- Contrôles à 0 défaut : `facons` (nouveau, avec image), `souple`, `menu`, `etats`, `amis`, `amis_etats`, `rejeu`, `masquage`, `melange`. Sans carte graphique, la native coûte environ 2,1 fois l'image agrandie, et les contours natifs encore plus : pas mesuré sur une vraie puce, d'où l'essai automatique.

## 2026-12-27 · Très légère vise 60 images/s

- **Résolution automatique** : entre 42 et 57 images/s, l'image perd un tout petit peu de netteté pour se rapprocher de 60, et la rend si cela ne sert à rien (avant, rien ne bougeait au-dessus de 42).
- **Moins à dessiner** : maisons de la vallée simplifiées (303 000 triangles au lieu de 348 000 près de la station, même image), étoiles à ramasser trop loin pour être vues plus envoyées à la carte (en forêt, 328 dessins au lieu de 370).
- **Test de fluidité** : dit pour les pires images si c'est la carte ou le processeur, et où.
- Contrôles à 0 défaut : `souple` (nouveau), `menu`, `etats`, `masquage`, `melange`. Gain réel pas mesuré sur le PC de son ami. Essayé sans effet : changer l'ordre de peinture des sapins du fond.

## 2026-12-26 · Tous les sons refaits

- Vraies prises de ski (CC0) : glisse en couches selon la vitesse et la neige, virages qui suivent l'appui, dérapage qui s'éteint, poudreuse feutrée, réceptions choisies selon la force, corps qui glisse pendant une chute, air pendant les sauts, câble sur le télésiège. Plus de notes qui tintent. Outil `tools/ecoute.py`.
- Son avis sur la vidéo : mitigé sur certains, à installer pour juger en jeu. Anciens sons gardés dans la version `fc3e9c7` (marche à suivre dans `CLAUDE.md`).

## 2026-12-26 · Matin, midi, nuit de pleine lune, heure affichée

- **Lumières** : matin (9 h 30), midi et nuit (21 h, pleine lune, étoiles, village allumé) en plus des quatre d'avant, rangées dans l'ordre de la journée, avec leur heure. Ombres des montagnes recalculées pour le matin et midi. L'heure qui avance va maintenant du matin au crépuscule ; la nuit reste fixe.
- **Heure affichée** : petite, au-dessus de la carte ; Réglages → « Afficher l'heure ».
- Contrôles à 0 défaut : `jour`, `menu`, `arbres`, `feuillage`, `melange` (nuit comprise). Fluidité de la nuit pas mesurée sur une vraie carte.

## 2026-12-26 · Rochers qui ne bougent plus en approchant ; moins de dessins inutiles

- **Rochers** (session « neige des pistes ») : pitons refaits entre 36 et 200 m, fondu au lieu de glissement entre les finesses. Haute : 0 à + 7 % selon la vue, en rendu logiciel. Film avant/après.
- **Moins de dessins inutiles** (sessions « tres-legere », « arbres », « village ») : groupes de sièges et de sapins vides, fond de forêt sans recherche d'ombre, relief fin des murs raides. Dessins en Très légère : forêt − 27 %.
- Contrôles à 0 défaut : `roches`, `cailloux`, `tri_rochers`, `sol`, `masquage`, `etats`, `arbres`, `feuillage`, `melange`. `pose_roche` : 3 arrêts nets sans cause visible sur 304, comme avant.

## 2026-12-26 · Quelques traces sur les pistes, qui vont quelque part

- Une à quatre descentes par piste (355 en tout, 519 km), chacune du haut en bas, avec le style d'un skieur : grands virages, moyens ou petits. Aux croisements, elles sortent des traces de l'autre piste ou les rejoignent (toutes les arrivées, 184 départs sur 195). Discrètes, le damage reste devant ; rien dans les bosses.
- Fichier de 3,3 Mo, lu secteur par secteur : 0,3 ms au pire. Contrôles `memoire` et `traces` : 0 défaut. Coût à l'image pas mesuré ; rien vu en Très légère.

## 2026-12-26 · Pistes : le damage revient ; tremplin remonté dans la pente ; test détaillé

- **Traces sur les pistes** (« pas cohérentes du tout, overwhelming ») : les passages dessinés d'avance, répétés tous les 20 m, sont retirés. Restent le damage, bien net, et les vraies traces. Celles des parties d'avant ne s'entassent plus sur les pistes : deux passages par allée, montrés en entier. La poudreuse garde tout. Vu en images avant/après à Belvédère. Un peu moins de travail pour la carte graphique.
- **Tremplin du Kilomètre Lancé** : remonté au milieu de la pente, au centre de la piste, 2,2 m de haut. De 60 à 130 km/h, 40 à 140 m de vol, retombée dans une pente de 24 à 32° ; à 170 km/h, 130 à 180 m, encore 18 à 25°. Toujours debout, tout droit.
- **Test détaillé** : bouton sous le résultat de « Tester la fluidité » ; une minute et demie, dit ce que coûte chaque partie de l'image. Déroulement vérifié sans carte graphique, jamais avec une vraie.
- **Fluidité mesurée par lui après le grand lot** : 127 à 195 images/s en Haute, but de 120 tenu.

## 2026-12-26 · Coût du grand lot en Haute, remesuré

- Outil seulement, le jeu ne change pas : `tests/cout_leger.gd --peinture` ne compte que le dessin, sans les recompilations du rendu logiciel.
- Poudreuse : + 3 à 4 % (annoncé avant : 12 à 15). Station : + 7,6 % (annoncé : 13 à 15), pas de coupable unique. Mesuré sans carte graphique ; attendre son « Tester la fluidité ».

## 2026-12-26 · Caméra plus douce en forêt, et un tremplin en bas du Kilomètre Lancé

- **Caméra** : quand un arbre passe entre elle et le skieur, elle se rapproche en douceur au lieu de bondir, et presque pas si l'on va vite. Images où elle bouge de plus de 0,9 m en un quart de seconde : 2,7 → 1,2 % lentement, 4,2 → 1,4 % à 40 km/h, 6,9 → 0,9 % à 70 km/h. Le reste de la caméra est inchangé (`cadrage`, `camera`, `regard`, `amis`, `rejeu camera` sans défaut nouveau). Nouveau contrôle : `camera_foret`.
- **Tremplin** : 1,8 m de haut, raide (32° à la lèvre), 6 m de large, 325 m sous la première ligne du radar, un peu sur le côté : on peut l'éviter. Mesuré : 80 à 90 m de vol à 130 km/h, près de 120 m à 160 avec l'élan plein, 30 m à 55 ; toujours retombé debout, tout droit. Médaille de la piste inchangée. Vu en images fixes, pas essayé avec de grosses figures.

## 2026-12-26 · Le grand lot : tout plus réaliste, et de nouvelles choses à faire
- **Skieur** : skis, chaussures, casque et bâtons détaillés, bâtons qui ont du poids, souffle dans le froid. **Pistes** : passages croisés, bourrelets, velours usé, tas en bas ; bourrelet éclairé du bon côté, taches bleues pâlies ; en Haute, ombres formées dès 60-70 m. **Poudreuse** : panache en volume, boules qui roulent.
- **Rochers** : pitons refaits avec leur collision, parois au vrai relief que la glisse suit. **Arbres** : vrais coussins de neige sur les sapins, pins gardés. **Village** : 61 boutiques, balcons, cheminées, voitures. **Ciel** : nuages nets et en volume. **Vent** sur les crêtes, **snowboardeurs** (un sur cinq).
- **Pour jouer** : revoir son saut (B), radar du Kilomètre Lancé et record, l'heure qui avance en montant (réglable), sons selon l'endroit, s'asseoir à côté d'un ami.
- **Coût** (rendu logiciel) : Très légère 5 à 18 % plus rapide qu'avant (mesuré avant les derniers rochers et arbres) ; Haute : piste +4 %, forêt 0 à +7, station +8 à +12, poudreuse +12 à +15, dont une part propre au rendu logiciel ; chargement +10 à +15 %. Allègement en cours.
- Vérifié : 46 contrôles, aucun défaut nouveau. Restes : 6 arrêts nets sur 376 contre les rochers (4 sur 400 avant), un pylône traversé 2 images par la caméra, ciel le même à chaque partie, voitures simples de tout près, notre trace déjà devant nous dans le rejeu. Jamais essayé : vraie carte graphique, manette, siège à deux avec un vrai ami ; sons mesurés, pas écoutés.

## 2026-12-26 · Chasse aux bugs : gares posées sur la neige, regarder un ami sans rien casser, salto qui se redresse en douceur
- **Gares** : 50 barrières sur 122 et 13 pieds flottaient, jusqu'à 6 m au Cabriolet ; ils suivent la neige, dessin et collision (152 défauts, puis 0), avec un socle de béton là où le sol s'éloigne. Toit du poste rogné pour les sièges à six.
- **Regarder un ami** depuis un slalom, un siège ou l'accueil : chronos, siège et cap retrouvés au retour. **Première personne** : plus jamais sous la neige pendant une chute.
- **Réception d'un salto** : le corps sautait de 33° en une image ; il finit de se redresser en une dizaine d'images (8° au plus). Glisse identique.
- Contrôles neufs : `amis_etats`, `gares`, `yeux`, `brutal` (390 000 images, 0 faute) ; `menu`, `etats`, `masquage` 0 défaut. Gares du Varet, du Mont-Blanc et du Cabriolet regardées en images. Immeuble vers (-1745, 2442) : pas reproduit. Restes : sièges qui coupent la tôle du capot ; coût des barrières séparées non mesuré (dessinées jusqu'à 450 m seulement).

## 2026-12-26 · Mémoire commune en direct, et plusieurs sessions en même temps

Fil commun `memoire/direct.md` (`memoire/direct.sh dire` et `lire`), montré tout seul pendant le travail par `.claude/hooks/direct.sh` (toutes les trois minutes au plus) et au début de chaque conversation. Outil pour regarder le jeu : `jeu/tests/vues.sh`. Deux sessions séparées ouvertes à sa demande : ciel et nuages, snowboardeurs ; la poudreuse suivra. Vérifié : les deux s'y sont annoncées au démarrage.

## 2026-12-26 · Gares de télésiège refaites, contact avec la neige
- **Gares** (`make_gares.py`, `gare.gdshader`) : capot moderne ou auvent en bois selon la remontée, mécanique visible, quais, portillons, filets, matelas, postes et cabanes, bouts de téléski. Collisions, quais et sièges inchangés.
- **Neige** : bord de piste irrégulier et éclairé par la neige voisine au lieu d'un ruban bleu ; poudre à l'ombre bleutée, plus mauve ; gerbe basse sous la carre sur piste ; ombre de contact sous les skis ; plus de marques de dameuse en labyrinthe aux jonctions (`make_groom.py`) ; presque plus de fenêtres allumées le jour ; petits sapins avec leur ombre.
- Accepté sur images. Coût, rendu logiciel : Très légère pas plus chère ; Haute +7 à +8 % à 12 m d'une gare (but de 5 % pas atteint), 0 à 95 m ; neige dans le bruit (−4 à +1 %).
- Vérifié : `telesiege`, `toits`, `masquage` 0 faute, `etats`, `menu`, `amis`, `empreintes`, `arrivees` 0 défaut, `departs` comme avant. Vu en images fixes seulement, jamais sur une vraie carte graphique.
- Reste : sièges qui coupent tout droit sous le capot et mordent sur le poste (déjà avant) ; gare du téléphérique ; liste des vieux télésièges à vérifier ; neige des sapins de tout près (un réglage de couleur ne suffit pas).

## 2026-12-26 · Bosses jusqu'au bord, grosses bosses à Tuffes, touche E en haut du télésiège, petite carte dix fois moins chère
- **Bosses** (`make_asperites.py`) : un second passage prolonge les champs jusqu'au bord des 14 pistes à bosses, 1 546 bosses de plus ; entre 2 et 4 m du bord, la neige bosselée passe de 37 à 85 % à Clair Blanc, de 50 à 97 % à Tuffes, de 65 à 95 % à Bois de l'Ours. Tuffes : bosses de 1,15 m au lieu de 66 cm (99 % sous 1,14 m).
- **Touche E** (`_arrivee`) : on arrive à 16-20 m du sommet du câble, là où la neige descend ; avant, jusqu'à 88 m (Droset), 81 m (Mont-Blanc). Transarc I et II : 37 et 43 m, le terrain n'offre rien de plus près. Les départs de chrono ne changent pas.
- **Très légère** : petite carte peinte une fois sur une feuille au lieu d'être redessinée à chaque image, 30 → 1,7 ms (rendu logiciel), environ 10 % de l'image ; **à-coups du processeur** : le tri de ce que la montagne cache parcourait 19 000 objets, 5 à 10 ms d'un coup une image sur sept, il ne touche plus que ce qui change (`masquage.gd`, 0 faute), pour toutes les qualités ; tissu du skieur sans les détails trop petits pour s'y voir.
- Médailles des 14 pistes recalées. Vérifié : `arrivees`, `departs`, `etats` (contrôle de la petite carte adapté), `menu`, `amis`, `hasard` 1, `clics`, `plan`, `carte`, `bords`, `bosses`, `bosses_droit`, `bosses_rythme`, `camera_bosses`, `asperites`. Pas essayé sur un vrai PC.

## 2026-12-25 · Lumière et ombres plus vraies, rayons de soleil
- Contre-jour : air qui s'allume vers le soleil, branches éclairées par derrière, ombres plus bleues, liseré du skieur ; brume moins épaisse en altitude, le Mont-Blanc se voit enfin depuis l'Aiguille Rouge.
- **Rayons** (`rayons.gd`, Moyenne et Haute) entre les sapins et derrière les crêtes ; force choisie et rendu acceptés par lui sur images. Il les trouvait un peu saccadés : fondu de 0,12 à 0,45 s, à-coups divisés par deux et demi.
- **Caméra** : quand un arbre ou un rocher la rapproche, elle descend et vise plus court. Skieur hors de l'image : 1,3 % du temps avant, 0 après ; pieds coupés : 1,8 puis 0,9 %.
- Coût, rendu logiciel, Haute : lumière +3 à 5 %, rayons de 0 à 3 % soleil de face ; rien en Légère et Très légère.
- Vérifié sur la version assemblée : `masquage`, `arbres`, `menu`, `empreintes`, `feuillage`, `camera`, `cadrage`, `amis`, `etats`, `fete`, `regard`. Reste : « Tester la fluidité » chez lui ; position du soleil en heure dorée (azimut 272° au lieu de 250°, proposée par l'agent, pas appliquée).

## 2026-12-25 · Caméra sans clic, mode spectateur, pseudos, figures légendaires
- **Caméra** : la souris la tourne sans clic, un frôlement ne compte pas, et elle revient seule derrière (Réglages → Souris). À l'arrêt elle garde la route puis glisse vers le bas de la pente ; un mur derrière : elle passe à côté. Mesuré (`cadrage`) : skieur mal cadré à l'arrêt près d'un mur, 47 % des images avant, 9 % après ; en descente, inchangée.
- **Spectateur** (`spectateur.gd`) : F ou le menu ; derrière l'ami ou par ses yeux, sa vitesse, sa carte, ses figures ; notre skieur attend et retrouve son élan. Format du réseau inchangé : les versions d'avant peuvent encore jouer avec.
- **Pseudos** : page à part, gardé d'une partie à l'autre, au hasard au départ ; changer de nom ou de tenue en route se voit tout de suite chez les autres (la tenue ne suivait pas).
- **Légendaire** : sixième niveau de fête et de difficulté (Quad Cork 1440 et 1800, 2880, Switch Triple Cork 1440), aurore boréale et accord `bravo_5`.
- Réglages : la page dépassait en bas, trois lignes passées à droite. Vérifié : `amis`, `reseau`, `camera` (69 030 images, aucun mur), `cadrage`, `regard`, `menu`, `fete`, `etats`, `libre`, `camera_bosses`, `telesiege` ; `siege_etats` : 1 défaut déjà là avant (debout sur le câble de la ligne 5, vers 687 m, le pylône fait tomber). Pas essayé : une vraie souris sous Windows, un vrai ami par Internet.

## 2026-12-25 · Montagnes du fond et paysage lointain
- Au-delà de la zone skiable (`loin.gd`, `loin*.gdshader`, `tools/make_loin.py`) : vrai relief, vraies forêts et vraies roches tirés des données de l'IGN, 97 000 arbres au bord ; la zone skiable vue de loin prend les mêmes couleurs. Relief proche et glisse inchangés.
- Accepté sur images ; la tache verte floue du bord sud est devenue de vrais sapins.
- **Coût**, rendu logiciel, cinq vues : Très légère −1 à −2 % en moyenne, Haute −2 % en moyenne et +12 % sur le grand panorama vers l'est ; 14 Mo de données, environ 36 Mo de mémoire graphique en plus.
- Contrôles refaits après assemblage avec les bâtiments : `figures_cables`, `etats`, `sol`, `masquage`, `empreintes`, `arbres`, `memoire` sans défaut, `telesiege` normal ; images en Haute et en Très légère.
- Reste : Mont-Blanc noyé dans la brume depuis l'Aiguille Rouge (à voir avec la lumière) ; versant boisé un peu uni au loin en Très légère ; vu en images fixes seulement, rien ne dit encore si ça scintille en mouvement.

## 2026-12-25 · Bâtiments en relief, porte-skis, télésièges et cabines refaits
- **Façades** (`facade.gdshaderinc`, `building.gdshader`) : bardage, planches, crépi et pierre d'après de vraies matières (`tools/make_murs.py`), trois genres selon le lieu, travées réparties sur toute la façade, fenêtres éclairées, bois mat au soleil.
- **Vrai relief de près** (`reliefs.gd`) : fenêtres creusées, volets à barres, linteaux, balcons à barreaux ajourés sur corbeaux, chevrons, socle, neige sur les appuis et au pied, stalactites. Construit par cases, sur un autre cœur ; tout le détail jusqu'à 45 m environ, plus rien au-delà de 70 m (Haute), 45 m (Moyenne), aucun relief en Légère et Très légère.
- **Remontées et porte-skis** (`make_station.py`) : sièges, pinces, cabines vitrées à deux finesses, râteliers ; passagers sans points blancs (`make_foule.py`).
- **Son avis** : accepté sur images ; règle : très détaillé de près, peu importe de loin.
- **Coût**, rendu logiciel, ancienne et nouvelle version : Très légère −7 à +7 % (dans le bruit) ; Haute +8 à +13 %, et +34 % devant Arc 1950 (première version du relief : +99 %). Le relief fait surtout des triangles, qui pèsent bien moins sur une vraie carte graphique : à confirmer par son « Tester la fluidité ».
- Vérifié : `toits` identique à avant, `batiments` 0 anomalie, `masquage` 0 faute, `etats` 0, `telesiege`, `rampes` 38/46 et `envol` 2 sauts de position au bord de la carte, comme avant. Pas vu sur un vrai écran, seulement en images fixes.

## 2026-12-25 · Bosses justes, liberté en l'air, figures sur câble, traces gardées et partagées
- **Bosses** (`_moguls` dans `skier.gd`) : on n'est secoué que par un vrai choc, la bosse qui monte d'un coup sous les skis ; plus jamais par une touche, ni à côté du champ. Gauche et droite tapotées sans tourner ne protègent plus. 71 départs de 12 s : tout schuss, 70 chutes (même sans choc) → 32 ; tapoter, 0 → 13 ; vrais virages en cadence, 1. À chaque chute, la bosse qui l'a causée fait 85 cm en médiane.
- **En l'air** : une touche tenue fait tourner jusqu'au bout, le jeu n'arrête plus au 180 ni après un salto. Robot qui garde la touche jusqu'au sol : vrille posée 15 fois sur 19, salto 6 sur 19 ; qui lâche une demi-seconde avant, sans regarder où il en est : vrille 17 sur 19 (avant : 19), salto 13 sur 19 (avant : 16 sur 18). Toutes les grosses figures restent possibles, jusqu'au 2160 et au Quad Cork 1800 (`figures_dures --extremes`).
- **Figures finies sur un câble, un siège, un rail ou un box** : comptées (« 360 sur câble »), payées 15 à 30 % de plus ; l'aide vise le câble sous la trajectoire. Contrôle `figures_cables`.
- **Réglages** : « Voir à travers les arbres » (Non : les sapins restent entiers, seules les branches collées à la caméra s'effacent) et « Traces partagées ».
- **Traces** (`memoire_neige.gd`, `relais/neige.js`) : gardées d'une partie à l'autre et mises en commun, anonymes ; 5 à 8 ko par km, moins de 4 ms dans une image au pire. Relais mis en ligne, lu depuis le jeu ; un envoi réel n'a été essayé que sur un relais local.
- Médailles recalées (152 parcours). Vérifié : `memoire`, `figures_cables`, `libre`, `arriere`, `menu`, `traces`, `empreintes`, `hasard` 1 à 3, `parc`, `figures_neuves`, relais (deux essais), images en Haute ; robots de chrono : 181 descentes sans chute sur 206, les chutes surtout tout schuss dans les bosses. Pas joué à la main, ni sur le PC de son ami.

## 2026-12-25 · Collisions et chutes plus réalistes
- **Chutes** (`ragdoll.gd`) : des réflexes au lieu d'un corps mou (jambes qui résistent, mains devant, ramassé en l'air, étalé en glissade, pieds ramenés vers l'aval, roulades), tirés au hasard pour chaque chute ; fixations qui lâchent une par une quand leur ski force ; sur piste il glisse au lieu de s'arrêter net. Corrigé : tombé la tête en bas, il se redressait un court instant.
- **Contre un obstacle** (`CHAIR`, `_bute`, `_choc` dans `ragdoll.gd`) : le corps n'était touché qu'en 13 points, un tronc passait entre les deux épaules et il retombait derrière l'arbre. Poitrine, ventre, cuisses, tibias et bras comptent maintenant ; plus le choc est fort, plus il accroche ; léger rebond ; la chute part de l'instant où la poitrine touche (`recule`). À 40 km/h, 10 cm à côté du centre du tronc : il repartait à 23 km/h, il s'arrête au pied. Contre un bâtiment, les points d'origine seulement (sinon corps étiré).
- **Chocs sans chute** (`heurt` dans `skier.gd`, lu par `vivant.gd`) : l'épaule touchée reste en arrière, le buste tourne, l'autre bras s'ouvre. Seuils de chute inchangés : on ne tombe pas plus souvent.
- **Articulations** (son retour sur le premier film : « il se désarticule, son corps rentre dans lui-même ») : hanche, genou, cheville, coude limités comme sur un vrai corps ; bras, jambes, buste, tête, skis et chaussures ont une épaisseur et se repoussent (`_joints`, `_epaisseurs`) ; la chaussure garde sa forme quand le ski part ; un ski qui tord la jambe se détache. Nouveau contrôle `articulations`, 240 chutes : 5,3 défauts durables par chute → 0,24.
- **Mesuré**, mêmes chutes, jeu du matin → maintenant (avant un dernier réglage de l'arrêt) : piste à 50 km/h, 1,9 → 2,2 s et 13 → 17 m ; à 72 km/h, 2,3 → 2,6 s et 21 → 29 m ; poudreuse à 72 km/h, 2,2 → 2,3 s ; fini sur le ventre 95 → 34 % (piste, 72 km/h). Calcul : 0,30 → 0,37 ms par pas, pendant une chute seulement.
- Vérifié sans défaut sur la version finale : `etats`, `apres_chute`, `empreintes`, `hasard` 1 à 4, `batons`, `feuillage`, `traces`, `amis`, `arriere`, `menu` ; `chutes` toutes sortes, 14 anomalies sur 642 (avant le dernier réglage) ; à surveiller, un corps étiré (rochers, 169 chutes) et un qui tremble (pylônes, 292) ; `chrono`, un quart des pistes, de rares écarts d'une seconde environ. Deux films montrés, images en Haute et en Très légère. Pas joué à la main.

## 2026-12-25 · Skieur plus vivant : le corps réagit, les vêtements bougent
- Film avant/après accepté ; il a demandé un noir un peu plus foncé que dans le film : fait (couleur et reflet du tissu noir baissés, tenues de couleur inchangées).
- **Corps** (`vivant.gd`, lu par `SkierBody.pose`) : poids et retard du buste, des bras et des jambes ; en virage, épaules presque à plat et jambes couchées, main extérieure vers la neige ; en saut, il se ramasse puis tend les jambes ; avant-bras devant le visage dans les branches ; rattrapage d'un seul bras. Corrigé : c'est le ski intérieur qui avance en virage, c'était l'autre. La glisse et la caméra ne changent pas.
- **Tissu** (`ski_wear.gdshader`) : ondule du côté abrité du vent, plis aux genoux, coudes et hanches selon la flexion.
- **Coût**, rendu logiciel, ancienne et nouvelle version en alternance : Haute, piste, trois passages, 2 413 ms en moyenne des deux côtés ; Très légère, 280 → 283 et 476 → 486 ms, dans le bruit (mesuré avant d'enlever le tissu des ombres) ; processeur, 0,05 ms par image. Pas mesuré sur une vraie carte.
- Vérifié sans défaut : `etats`, `batons`, `arriere`, `amis`, `hasard` 1 à 4, `traces`, `empreintes`, `feuillage`, `menu`, `voie`, `passants`, `chutes` (sapins) ; `chutes` (creux), 4 départs lents et 1 saut de position, et `envol`, 2 sauts de position : déjà là avant ; `figures_neuves`, seul le 3240, retiré du jeu, n'est jamais posé ; `corps`, à peu près comme avant (bâton à travers un ski 13 fois contre 11, main dans la jambe 14 contre 22). Images en Haute et en Très légère mobile. Pas joué à la main.
- Reste : les amis et les autres skieurs gardent l'ancienne pose ; chutes un peu plus réalistes, à voir avec lui.

## 2026-12-25 · Arbres qu'on touche : vrai tronc, feuillage qui bouge
- **Collision** : avant, un cylindre invisible de 1,3 m arrêtait net au milieu des branches. Maintenant seul le tronc dessiné arrête (environ 34 cm de rayon pour un sapin de 19 m) ; le feuillage se traverse et freine, plus fort près du tronc, à la forme de chaque essence. Même règle pour le corps qui tombe.
- **Feuillage** : les branches s'écartent du skieur au contact, dans le sens du passage, puis reviennent en se balançant (2,7 s), ombres comprises, dans toutes les qualités ; la neige des branches tombe sur le passage, le bruit suit la quantité de feuillage. Elles ne s'effacent plus entre la caméra et lui avant qu'il les ait touchées.
- **Mesuré sur 24 sapins** : à 43 km/h et 80 cm du tronc, 24 chutes sur 24 → 0, 21 % de vitesse perdue ; en plein tronc, toujours la chute. Couloirs de forêt à 65 km/h : 16 chutes → 8.
- Vérifié : `feuillage` (nouveau, 3 tirages), `etats`, `hasard` 1 à 4, `arbres`, `menu`, `empreintes`, `traces`, `voie`, `batons`, `corps`, `masquage`, `betes`, `poudre`, `arriere`, `amis`, `telesiege`, sans défaut ; `chutes` (sapins et creux) et `envol`, mêmes résultats qu'avant ; `nature` parmi les sapins, 5 anomalies sur 501 contre 2 sur 482 (surtout l'aide qui débloque un robot coincé contre un tronc). Films de côté et vue du jeu en Haute, épicéa, pin cembro et mélèze, Très légère mobile.
- **Coût** en forêt dense, rendu logiciel, vue fixe : Haute 3 968 → 4 038 ms, Très légère 380 → 372 : dans le bruit. Pas mesuré pendant la traversée, ni sur une vraie carte.
- **Médailles** : 28 parcours de forêt et itinéraires durcis (− 6 % en moyenne), on y passe plus vite ; pistes inchangées.
- Reste : amis et skieurs du domaine ne font pas bouger les branches ; petits sapins du bord des pistes penchent encore d'un bloc. Pas joué à la main.

## 2026-12-25 · Traces revenues sur la piste, chutes qui marquent la poudreuse
- **Piste** : la neige vive effaçait nos traces autour du skieur ; elles sont revenues, un peu plus nettes, de près comme de loin.
- **Chute** : le corps s'enfonce et creuse à sa forme (jusqu'à 36 cm), avec sillon, neige rejetée et gerbe ; le creux reste quand on repart et quand on revient. Skis déchaussés visibles, avec leur propre trace. Marque légère sur piste.
- Vérifié par l'agent : `empreintes` (nouveau, avec et sans écran), `traces`, `amis`, `etats`, `menu`, `arriere`, `batons`, `sauvegardes`, `hasard`, `chutes` (moitié des lieux ; un « coincé » en pente raide, déjà là avant), images en Haute, Moyenne et Très légère mobile. Coût en poudreuse dans le bruit en rendu logiciel. Pas joué à la main, pas mesuré sur une vraie carte.
- **Version réunie du 2026-12-25** (arbres, rochers, traces, masquage), relancé sans défaut : `empreintes` (avec et sans écran), `etats`, `menu`, `hasard` 1 à 3, `voie`, `batons`, `traces`, `sauvegardes` (6 cas), `masquage`, `arbres`, `sol`, `corps`, `poudre`, `amis`, `envol`, `betes`, `arriere`, `telesiege` ; `chutes`, un coincé sur un toit ; images en Haute et en Très légère mobile.
- Reste : traces des amis et des skieurs du domaine encore plates en poudreuse, leurs chutes ne creusent pas.

## 2026-12-25 · Rochers : on ne vole plus au-dessus des creux (sur la branche)
- **Cause** : les parois, de grands triangles invisibles de dos, étaient posées 42 cm (jusqu'à 4 m) au-dessus de la neige, et le skieur tenait dessus. La neige monte maintenant jusque sous la roche (`tools/make_assises.py data`) et la physique ne tient plus à plus de 15 cm au-dessus d'elle (`Solids.cliff` ; `paroi` : telle que dessinée). Pistes, snowpark et abords des bâtiments inchangés.
- Points de paroi à plus de 25 cm : 76,8 % → 0,12 % ; à plus de 50 cm : 118 190 → 0. En échange, skis enfoncés de plus de 35 cm dans la roche sur 0,67 % des points.
- Ombres et plan recalculés (0,4 % et 0,1 % des points changent) ; gens du domaine replacés (`gens.json`) : `passants` bon, `foule` sans apparition ni disparition visible, un skieur dans un mur une fois en 25 min.
- Vérifié sur la version réunie : `sol` (nouveau), `roches`, `envol`, `masquage`. `chutes` parmi les rochers, mêmes tirages, avant / maintenant : départs lents 11 sur 343 / 10 sur 317, relevés dans la roche 7 / 6 : pareil ; un seul coincé, dans un autre tirage (84 chutes). Par l'agent : `etats`, `hasard`, `voie`, `betes` ; `cailloux`, 1 lévitation sur 185 (départ coincé entre trois blocs géants, déjà possible avant, plus fréquent là) ; `nature` sur les parois, 3,9 % d'anomalies contre 2,9 %. Pas joué à la main, endroit exact de la capture non retrouvé.
- Reste : pitons en pyramide trop régulière, à remodeler.

## 2026-12-25 · Ce que la montagne cache n'est plus dessiné, lumière de la Haute partout
- **Masquage** (`masquage.gd`), toutes qualités : dix fois par seconde, une tâche de fond juge quels sapins, rochers, maisons et blocs de terrain sont derrière une crête ; ils ne sont plus dessinés, leur ombre reste. Image identique (comparée à huit endroits).
- **Coût en Très légère**, rendu simplifié logiciel, avec et sans en alternance, huit endroits : triangles − 5 à − 34 %, appels de dessin − 11 à − 42 %, calcul − 3 à − 13 %. Haute, un seul endroit (piste) : − 19 %, − 38 %, − 12 %. Gain presque nul face à la vallée ouverte. Tâche de fond : environ 6 ms par calcul. Pas mesuré sur une vraie carte. En Très légère, la résolution monte d'elle-même si la fluidité le permet.
- **Sapins lointains** (`sapin_loin.gd`) : 24 → 18 triangles dès 280 m, 6 → 4 au fond ; vue en poudreuse, masquage compris : 454 000 → 369 000 triangles.
- **Bilan honnête** (`perf`, rendu logiciel, version d'avant contre version réunie, Très légère mobile) : 13 à 26 % de triangles en moins, processeur 1,95-2,70 → 1,67-2,02 ms, mais temps d'image inchangé (− 3 à + 5 %, bruit) : c'est la surface à peindre qui coûte, pas les triangles. Haute, même image avec et sans masquage : − 1 % en poudreuse, − 7 % en lisière.
- **Lumière** : celle de la Haute (`_beau`, `Mood.vraie`) vaut maintenant pour toutes les qualités : plus d'ombres bleu vif ni de ciel très orange. Des couleurs seulement, aucun coût.
- **Essayé, écarté** : les arbres réalistes en Très légère, + 40 à + 60 % de calcul en forêt malgré 30 % de triangles en moins.
- Vérifié : `masquage` (nouveau, 0 faute), `arbres`, `etats`, `menu`, `hasard`, images en Très légère et Légère (rendu simplifié) et en Moyenne. Pas joué à la main.

## 2026-12-25 · Arbres réalistes et lumière plus vraie (qualité Haute)
- **Quatre essences refaites** (épicéa, épicéa chargé, pin cembro, mélèze d'hiver) à partir de rameaux scannés (Poly Haven, CC0), neige posée le long des branches, les mêmes de près et jusqu'au fond ; petits sapins du bord des pistes compris. Au loin, une image par arbre, éclairée par son relief, relève en fondu arbre par arbre. Ombres d'aiguilles de près, bords adoucis par le lissage 4X.
- **Lumière** (`Mood.vraie`) : soleil moins orange, ombres et ciel moins bleus et moins roses, dans les quatre ambiances ; le crépuscule reste chaud. Les autres qualités ne changent pas.
- **Coût en rendu logiciel, mesures bruitées (± 10 %), avant → après** : forêt dense 5 567 → 5 527 ms de calcul, lisière 3 997 → 4 127. Triangles : image 1 668 000 → 919 000 et 1 033 000 → 806 000, ombres 1 789 000 → 788 000 et 2 145 000 → 1 322 000 ; un peu plus d'appels de dessin (+ 10 à 14 %). Fichiers : + 6 Mo. Pas mesuré sur une vraie carte.
- Vérifié : `arbres` (nouveau), `menu`, `etats`, `hasard`, film de 1,7 s en forêt, images dans les quatre ambiances. Pas joué à la main.

## 2026-12-25 · Poudreuse : la neige se creuse vraiment sous les skis
- **Le « disque »** était un petit dôme de neige collé sous ses pieds : supprimé. À la place (`neige_vive.gd`), une vraie tranchée qui reste, avec son ombre, ses bords éboulés, la neige rejetée du côté extérieur du virage et poussée devant les tibias ; les spatules sortent de la neige peu à peu ; réception de saut, corps tombé et pointes de bâtons laissent leur creux. Skis plus enfoncés à l'image (la glisse ne change pas).
- **Gerbes** : leur direction était tournée deux fois, la neige partait de travers et ne se voyait presque pas. Corrigé, avec en plus des paquets de poudreuse qui partent de la carre et des tibias (`jet.gdshader`).
- **Coût en poudreuse**, rendu logiciel, mesures bruitées : Haute + 4 à 8 %, Très légère (rendu simplifié) entre − 6 et + 15 % selon le moment, environ + 5 %. Rien ailleurs. Pas mesuré sur une vraie carte.
- Vérifié : images en Haute, Moyenne, Légère et Très légère en rendu simplifié (virages, saut, chute), film, mémoire stable ; `etats`, `hasard`, `menu`, `traces`, `sauvegardes` (le test oubliait de remettre la limite d'élan), `amis`, `batons`, `chutes`, `corps`, `poudre`, `arriere`. Pas joué à la main.
- Retouche juste après : talons de skis nets dans la tranchée (ils avaient un bord en dents de scie) ; revu en images en Haute et en Très légère, `etats` relancé, coût non remesuré.
- Reste : amis et skieurs du domaine gardent les anciennes traces plates, et les nôtres aussi au-delà de quelques mètres.

## 2026-12-24 · Rochers : roche en bancs, neige posée dessus, plus légers
- **Dessin** (choix C de l'utilisateur) : blocs taillés en bancs, fissurés, foncés, coussins de neige sur les replats, congère au pied, même neige que le sol ; parois raccordées. Textures Poly Haven CC0. Quatre finesses, choisies bloc par bloc, avec un passage continu.
- **Coût des rochers seuls, en rendu logiciel, mesures bruitées** : Haute − 10 % ou plus, Moyenne pareil, Légère − 24 à − 42 %, Très légère − 24 % ou plus, en rendu simplifié environ − 38 %. En échange : 11 à 19 % d'appels de dessin en plus, + 66 Mo de mémoire, + 1,4 Mo de fichiers. Pas mesuré sur une vraie carte.
- **Clignotement en mouvement** : complet, 3 à 14 fois moins de loin, un peu moins à deux fois moins à mi-distance, pareil tout près. Rendu simplifié : moins à 300 m, **un peu plus à 120 m** (0,05 → 0,11 % des points), à reprendre.
- **Relevé parmi les rochers** : les nouveaux blocs penchent et le retenaient deux fois plus souvent. Un blocage se défait plus vite juste après une chute, et un deuxième au même endroit l'envoie droit vers le bas (avant, aller-retour entre deux blocs). Départs lents : 4,2 % avant, 8,7 % avec les nouveaux rochers seuls, 2,6 % maintenant ; plus aucun « coincé » sur 575 chutes.
- Vérifié : `roches` (nouveau), `cailloux`, `chutes`, `envol`, `nature`, `etats`, `hasard`, `arriere`, `telesiege`, `voisins`, `toits`, `defauts`, `gain`, `menu`, `foule`, `passants`, `figures_dures`, `figures_neuves`, `betes`, `voie` ; images en quatre qualités et en rendu simplifié. Pas joué à la main.

## 2026-12-24 · Essai : élan sans limite
- À sa demande, Réglages → « Limite d'élan » (Oui au départ). Sur Non, les figures s'additionnent sans plafond ; la jauge reste pleine et le pourcentage continue de monter ; les temps du chrono et du slalom ne sont pas gardés.
- Mesuré par des robots en schuss, avec 30 / 60 / 100 % d'élan constant : Cachette 167 / 202 / 253 km/h, Aiguille Rouge 158 / 194 / 242 ; snowpark, plus long saut 70 / 89 / 101 m, plus haut 15 / 23 / 26 m, passages avec chute 0, 0 et 2 sur 12. Quatre grosses figures d'affilée donnent environ 41 %.
- Vérifié : `gain` (cas ajouté), `menu`, `fete`, `etats`, `hasard`, image de la jauge à 62 % et des Réglages. Pas joué à la main.
- Progression choisie par l'utilisateur, notée dans `CLAUDE.md` ; rien de construit.

## 2026-12-24 · Skieurs qui ne disparaissent plus, vie dans la station
- **Sur les pistes** : chacun va jusqu'en bas, puis rejoint la file et monte sur un siège, déchausse et part à pied, ou s'arrête au bord ; il souffle parfois en route. On ne retire quelqu'un que hors de vue, sinon en fondu de 1,4 s. Disparitions visibles en 25 min simulées : 68 → 0 ; apparitions : 65 → 0.
- **Dans la station** (`passants.gd`) : marcheurs (skis sur l'épaule), groupes qui parlent, terrasses, files qui avancent ; ils nous regardent, s'écartent, tombent si on les percute. Corps des skieurs, mouvements faits par nous (`tools/bake_passants.gd`).
- Vérifié : `foule`, `passants` (nouveaux), `etats`, `hasard`, `traces`, `telesiege`, `croisement`, `voisins`, `amis`, `sauvegardes`, `menu`, `casques`. `siege_etats` : un défaut (« Pylône ! »), déjà là avant. Calcul en Très légère : un peu moins sur piste, + 0,1 ms par image en station ; image entière, pas de différence mesurable en rendu logiciel. Pas joué à la main, pas mesuré sur une vraie carte.
- Reste : 52 fins de piste sans rien autour (on s'y arrête au bord), passagers des sièges qui changent d'un coup sous le toit des gares, personne n'a de tasse en terrasse.

## 2026-12-24 · Chemins des itinéraires : « Bords » au départ
- Choix de l'utilisateur sur maquettes : deux bords, « la zone entre les barres un tout petit peu éclairée ». `Voie.DEPART` = Bords ; lumière du milieu 0,16 → 0,27 (`milieu` dans `voie.gdshaderinc`), après comparaison de trois niveaux, et vraie lumière chaude à l'ombre (`eclat`) : la teinte seule y virait au mauve.
- Vérifié : `voie`, `menu`, images en Haute et en Très légère avec le rendu simplifié (forêt et haute montagne, ombre et soleil). Pas joué à la main.

## 2026-12-24 · Casques et bonnets, huit tenues, chemins colorés
- **Casques** : 14 de plus que le noir d'origine (visière, arête, freestyle, course, bonnets), modèles à nous, réglage « Casque », vus chez les amis. **Huit tenues** manteau + pantalon (22 en tout). Tout est libre.
- **Chemins** : sur les itinéraires seulement (Forêt 1, Face est…), film translucide posé sur la neige, vert en forêt et dans les bois, orange ailleurs, qui s'allume à moins de 85 m et s'efface au loin, sous les skis et sur les pistes. Trois dessins dans les réglages. Fanions de Bois de Planchamp et de Forêt de Pierre Grosse passés au vert.
- **Multijoueur : échanges en version 2**, tous les amis doivent mettre le jeu à jour ensemble.
- Vérifié : `voie` et `casques` (nouveaux), `menu`, `etats`, `hasard`, `amis`, `reseau`, `sauvegardes`, `batons`, `corps` ; images en Haute, Moyenne, Légère et Très légère. Pas joué à la main, pas mesuré sur une vraie carte graphique (en rendu logiciel, écart du film dans le bruit).

## 2026-12-24 · Sauts moins hauts, réception de très haut plus juste
- Demandé par l'utilisateur (« on s'envole un peu trop ») : pesanteur + 5 % en l'air seulement, jambes 5 % moins hautes, élan compté pour les 2/3 dans les jambes. Première table noire : 4,3 → 4,0 m sans élan, 6,7 → 5,7 m avec + 30 %. Le 3240, plus jamais posé par le robot, est retiré de la collection (111 figures ; toutes posées au moins une fois par un robot).
- Trouvé en vérifiant, déjà là avant : tombé de très haut (40 m) sur une neige un peu penchée, un skieur bien droit était jugé « de travers », parce que le choc déviait sa trajectoire avant le jugement. Corrigé (`vise` dans `skier.gd`).
- Vérifié, comparé à la version d'avant : `parc`, `parc_vols` (0 chute), `tremplins`, `toits`, `libre`, `plat`, `telesiege` (s'asseoir à 40-50 km/h un peu plus rare), `brouillon` (soigné 8 → 6 % de chutes, au hasard 32 %), `figures_dures`, `figures_neuves`, `figures_rails`, `gain`, `envol`, `arriere`, `etats`, `hasard`. Tremplins pris à 70 km/h en gardant une flèche tenue jusqu'au sol : plus de chutes de travers (21 → 60 sur 211), il faut lâcher. Médailles non refaites : la glisse au sol ne change pas. Pas joué à la main.

## 2026-12-24 · Élan à 30 % sans relance, 39 figures de plus, pancartes doublées, écran plus sobre
- **Écran** : nom de la piste seul au chrono, plus de phrase sous la jauge, nom des figures au milieu, sous les skis ; les nouveautés s'annoncent en haut.
- **Élan** : 30 % au plus, un tiers de moins par figure, 20 s chacune, sans relancer les autres ; la jauge montre un morceau et un petit trait de temps par figure.
- **Figures** (73 → 112, plus 5 exploits d'enchaînement) : Misty, Rodeo, Rewind, Late, rotations jusqu'au 3240, quatre grabs avec V (stick droit enfoncé à la manette). Corrigé : retaper vite Espace ne changeait pas de grab.
- **Pancartes** : 723 → 1557, une tous les 84 m, numérotées jusqu'en bas.
- Vérifié : `gain`, `fete`, `figures_neuves` (nouveau : chacune posée par le robot), `corps` pour les grabs, snowpark avec 32 % de vitesse en plus (0 chute sur 231 sauts), `etats`, `hasard`, `menu`, `collection`, `arriere`, `amis`, `batons`. `figures_rails` (nouveau) : 450 out et Salto out possibles. Pas joué à la main ; coût des pancartes en plus pas mesuré sur un vrai PC.

## 2026-12-24 · Jauge d'élan, figures fêtées selon leur difficulté
- **Jauge** en haut à droite (sous le chrono quand il y en a un), seulement quand on a de l'élan : barre pleine à 20 %, trait fin pour le temps qui reste, battement les trois dernières secondes. Deux lignes l'expliquent aux trois premières figures de chaque partie. Remplace le petit pourcentage au-dessus de la vitesse.
- **Fête** : cinq niveaux. 180 et 360 blancs et sans son ; puis jaune, or, orange, rose et or, nom plus grand et plus longtemps, reflet sur les lettres dès le Double Cork 720, accord de bois de plus en plus plein (1,3 à 4,4 s). Switch, grab et pourcentage passent sur une petite ligne sous le nom, qui ne touche plus le skieur.
- Vérifié : `fete` (nouveau), `menu`, `collection`, `etats`, `hasard`, images en rendu complet et simplifié, vidéo avec le son. Pas entendu en jouant ; le volume des accords est réglé par calcul.

## 2026-12-24 · Enchaîner pour s'envoler ; traces de ski qui restent, celles des autres aussi
- **Élan** : chaque figure relance les 15 s de tout l'élan déjà gagné, et l'élan sert aussi à l'impulsion des jambes. Première table de la ligne noire, avec 20 % d'élan : 4,3 → 5,8 m au-dessus de la lèvre, 2,6 → 3,2 s en l'air, réception toujours sans choc dangereux.
- **Traces** (`tracks.gd`) : un segment s'allonge en ligne droite au lieu d'en ajouter un tous les 30 cm ; environ 50 km de traces gardés au lieu de 3, même après un changement d'endroit. Les amis en laissent, même loin de nous ; les skieurs du domaine aussi, à moins de 300 m de nous. Elles durent le temps de la partie, et celui qui rejoint ne voit que celles faites après son arrivée.
- Au loin, les traces se hachaient en pointillés (plus fines qu'un pixel) : élargies à un pixel et pâlies d'autant (`tracks.gdshader`), rendu simplifié compris.
- Vérifié : `traces` (nouveau), `gain`, `amis`, `hasard`, image des traces. Environ 0,1 ms par image de calcul ici. Pas joué à la main, pas essayé entre deux vrais PC.

## 2026-12-24 · Figures qui donnent de la vitesse, réceptions et médailles plus dures, marche arrière plus lente
- **Figures** : une figure posée donne de la vitesse en plus pendant 15 s (360 → 2 %, Backflip → 3 %, Double Cork 720 → 9 %, Triple Cork 1080 → 13 %), × 1 à 1,5 selon l'arrivée, 20 % au plus en tout, effacé par une chute. Remplace le « temps retiré au chrono », essayé le même jour puis changé par l'utilisateur. Ordre de grandeur : 9 % pendant 15 s font gagner 1,4 s ; un 360, 0,3 s.
- **Réceptions** : lâcher les touches n'importe quand se posait presque toujours, parce que le jeu finissait seul la rotation. Aide réduite sur les vrais sauts, entière sur les petits ; angles permis environ 10 % plus serrés. Joueur qui appuie au hasard (`tests/brouillon.gd`, nouveau) : 25 → 32 % de chutes ; joueur soigné inchangé sur les figures courantes, double salto un peu plus dur (posé 85 → 77 % depuis un siège à 17 m).
- **En arrière** : 65 → 54 km/h sur la même pente (64 à l'endroit). **Médailles** : or − 5 % en médiane, argent − 7 %, bronze − 10 % ; aucun robot n'atteint l'or sans figure. Slalom : 85,0 / 87,5 / 92,0 s.
- Vérifié : `gain` (nouveau), `brouillon`, `arriere`, `plat`, `libre`, `toits`, `parc`, `parc_vols` (aucune chute), `envol`, `apres_chute`, `etats`, `menu`, `hasard`, `sauvegardes`. Pas joué à la main ; aucune descente en or prouvée par un robot. Figures extrêmes toujours possibles, sans élan (`figures_dures` : 2160, Quad Cork 1800, Triple Cork 1620…) ; Double Cork 720 plus rare au snowpark pour le robot (50 → 18 fois). Ce robot ne sait pas faire deux grabs dans un saut, déjà vrai avant.
## 2026-12-24 · Bord de piste en vrai relief, détail de la neige progressif
- Demandé par l'utilisateur (« des ombres sans relief, des trucs bleus bizarres » ; neige « pas assez crescendo »). **Bord** : le trait était peint en sombre quel que soit l'angle ; maintenant l'œil voit une vraie marche (arête claire arrondie, face visible seulement depuis la piste, ombre portée au soleil), au tracé plus calme. **Neige** : grandes ondes visibles jusqu'à 2 km, puis coussins, rides et grain, chacun fondu sur une longue distance ; le relief se lit aussi à l'ombre.
- Seuls les shaders changent (`terrain.gdshader`, `cristal.gdshaderinc`) : ni physique, ni `moguls.bin`, ni médailles.
- Vérifié en images : ombre et soleil, quatre qualités, rendu simplifié, quatre lumières, forêt, bosses, snowpark ; dix images successives : pas de fourmillement au loin, un peu plus de mouvement au premier plan (le détail qui défile). Coût en rendu logiciel, mesures bruitées : environ + 3,5 % en Haute, rien de mesurable en Moyenne ni en Très légère.
- Reste : au-delà de 40 m le bord a encore de petites dents, pâles ; en Très légère à l'ombre, il est assez doux. Pas joué, pas mesuré sur une vraie carte graphique, pas d'image en QHD.

## 2026-12-24 · Neige « Cristal »
- Choisie par l'utilisateur sur trois maquettes. Neige froide et très blanche, creux bleutés, coussins et rides de vent, bourrelet arrondi au lieu de « papier plié », cristaux très fins qui s'allument selon l'angle et **rapetissent avec la distance** (sa demande). Rochers, pieds des sapins, snowpark et flocons accordés ; quelques cristaux flottent dans l'air en Haute.
- Rendu simplifié (PC de son ami) : les traces de ski sortaient deux fois trop sombres, corrigé.
- Vérifié : images dans trois qualités (pas Légère), quatre lumières, poudreuse, piste, bosses, forêt, station, snowpark, rendu simplifié, une image en QHD ; `etats`, `menu`, `hasard`, `sauvegardes`, `amis`, `parc` sans défaut. Coût en rendu logiciel : + 3 % en Haute, + 7 % en Moyenne, rien de mesurable en Très légère. **Pas mesuré sur une vraie carte graphique.**
- Pour qui relance les contrôles : passer par `tests/banc.sh` ; sans `--fixed-fps 60`, `etats` et `menu` annoncent de faux défauts.

## 2026-12-24 · Multijoueur sans être sur le même wifi : relais en ligne
- Avant, entre deux maisons, tout dépendait de la box (UPnP). Nouveau : `relais/`, un petit programme gratuit chez Cloudflare vers lequel chacun se connecte ; code de six signes, adresses Internet jamais montrées. S'il ne répond pas (8 s), le jeu repasse par la box. Si le PC de celui qui invite s'éteint, les amis l'apprennent en 10 à 20 s.
- Vérifié à travers Internet, depuis une seule machine : `tests/reseau.gd` (3 joueurs), `tests/amis.gd` (le jeu entier), `relais/essai.mjs` (salle pleine, inondation, départs) ; trajet 50 à 60 ms, mouvement lisse. Chemin direct toujours bon. **Pas encore essayé entre deux vrais PC** ; consommation de l'offre gratuite calculée, pas mesurée.

## 2026-12-24 · Bords de piste, câbles, amorti, bâtons
- **Bords** : la poudreuse dépasse maintenant la piste de 27 à 57 cm presque partout, avec la coupure de la dameuse et des petits blocs de neige ; l'ombre large et découpée est partie. Pas de marche autour des petits îlots (poteaux, arbres), des gares, des sauts ni du snowpark.
- **Câbles et rails** : plus de chute quand on perd l'équilibre, il retombe debout (92 % des cas ; le reste heurte un pylône, un sapin, un rocher). **Amorti** : il se baisse selon la force du choc puis se redresse en 0,6 s. **Bâtons** : 412 téléportations dans l'essai avant, 0 après.
- Trouvé en vérifiant : se poser près d'un bord jetait de côté ; la réception suit maintenant la pente générale.
- Vérifié : une vingtaine de contrôles comparés à la version d'avant, images Haute, Légère et Très légère (rendu simplifié compris), pas de coût mesurable en Très légère, 16 parcours chronométrés à moins de 1 % près (médailles gardées). S'asseoir sur un siège montant : 64 réussites au lieu de 70 dans l'essai. Pas joué à la main.
- Vu en passant : le rendu de secours OpenGL (non utilisé par nos versions) affiche mal le sol et les rochers, déjà le cas avant.

## 2026-12-24 · Toujours un moyen de se poser, même sur du plat
- Demandé par l'utilisateur (sauts du télésiège du Clocheret). Cause : sur du plat, plus de 28 m de chute faisait toujours tomber, et dès 12 m un salto à 30° près était refusé, avec « Réception trop violente » pour tout message. Maintenant l'angle permis se resserre peu à peu avec le choc (`DROIT`, `AXE`, `_marge` dans `skier.gd`), sans limite de hauteur sur la neige ; le message dit ce qui manquait (salto trop court, trop long, de travers).
- Joueur imprécis simulé (`tests/plat.gd`, nouveau) : double backflip d'un siège à 17 m, 57 → 85 % ; chute de 40 m, 0 → 100 %, mais presque la moitié de l'élan perdue. Snowpark inchangé (mêmes sauts réussis) ; grandes falaises plus indulgentes.
- Vérifié : `parc`, `parc_vols`, `libre`, `toits`, `envol`, `hasard`, `etats`, `apres_chute`, descentes et slaloms. Pas joué à la main.

## 2026-12-24 · Choix d'image détaillés
- Réglages → « Choix détaillés » : qualité générale, puis résolution, contours, neige et matières, ombres, sapins, décor au loin, neige soulevée, autres skieurs. Chaque ligne s'explique en une phrase ; la montagne reste visible à droite, avec les images par seconde. Un détail changé affiche « Haute modifiée » ; changer la qualité générale remet tout d'accord.
- Vérifié : `tests/menu.gd` (clavier, souris, enregistrement), `etats`, `hasard`, sauvegardes, et trois mélanges de niveaux en image, rendus complet et simplifié. Le gain de chaque choix en images par seconde n'est pas mesuré.

## 2026-12-24 · Nouvel affichage et nouveau menu (figure 1, menu 1)
- Tout en Overpass blanche, sans cadre : vitesse seule en bas à droite, nom de la figure au-dessus (1,8 s), nom de la piste près de la petite carte (2,6 s) ; chrono, messages et découvertes sans fond non plus. Les points ne s'affichent plus à chaque figure, ils sont dans le Carnet.
- Menus : liste à gauche, l'option choisie grossit entre deux flèches ; réglages en deux colonnes, « ◀ valeur ▶ », ← et → changent, clic sur les flèches aussi. L'Aiguille Rouge n'est plus à l'accueil : elle se prend sur le plan. Fond flou : `shaders/voile.gdshader`.
- Vérifié : `tests/menu.gd` (nouveau : toutes les lignes au clavier, souris, flèches), `etats`, `hasard` deux graines, sauvegardes, `amis`, `parc`. Images regardées en Haute seulement.

## 2026-12-24 · Livraison de la nuit : 19 points du testeur, chasse aux bugs, multijoueur, deux tours d'agents
- Tout ce qui était marqué « sur la branche » ci-dessous est maintenant sur `main`.
- Vérifié sur la version finale : une soixantaine de contrôles, 4 descentes et 5 slaloms (seule chute : le bâtiment en bas de Mont-Blanc à 130 km/h, connue), sauvegardes, vraies touches et vraie souris, images dans trois qualités (Haute, Légère, Très légère). Rien joué à la main, rien mesuré sur une vraie carte graphique, multijoueur jamais essayé entre deux maisons.
- Connus : 7 rampes sur 46 demandent plus d'élan ; ligne 20, petit saut de position près de la gare ; ligne 22, bâtiment en haut ; caméra frôlant un mur quelques images à (-1157, -1949).

## 2026-12-24 · Médailles recalées (sur la branche)
- 152 parcours refaits par les deux robots sur la glisse finale : médiane + 3 % ; pistes à bosses + 20 à 30 % (Tuffes 60,9 → 79,9 s), Fond Blanc 47 → 35 s (départ déplacé), quelques forêts − 20 à − 27 %. Slalom vérifié, inchangé.

## 2026-12-24 · Tour 2 de l'artiste, les deux tours réunis (sur la branche)
- **Haute** : nuages réécrits (plus d'éventail), parois en bancs de neige couchés, bourrelet irrégulier dans la poudreuse (`sillage.gdshader`), volutes, tissu lisible à l'ombre ; lointains plus contrastés (Moyenne aussi). **Partout** : crépuscule bleu et orange au lieu de violet.
- Repris après l'agent : le bourrelet couvre de nouveau le milieu des skis ; neige détaillée des branches lointaines non gardée (coût en forêt non prouvé, gain à peine visible).
- Figures : double salto adouci (joueur moyen simulé : 78 à 88 % posés, souvent en vacillant) ; 2160 et quadruples toujours possibles (`figures_dures --extremes`).
- Reste : sillage pâle au soleil, sapins proches « papier plié », parois encore moins massives que des vraies.

## 2026-12-24 · Tour 2 de l'optimisation (sur la branche)
- **Très légère** : ombres des sapins projetées un arbre à la fois, à moins de 50 m (forêt dense : 121 000 → 47 000 triangles d'ombre ; 7 à 18 % de calcul en moins, forme des ombres un peu changée). Dernier recours : si l'image reste sous 42 images/s à la résolution la plus basse, le décor s'allège en deux paliers (« décor allégé 1 / 2 » dans le test de fluidité).
- **Toutes** : rochers par carrés de 256 m, plus d'ombre pour les petits cailloux lointains (Haute en poudreuse : 30 % de triangles d'ombre en moins, même image, pas de gain de temps constaté) ; gerbes et traces préparées dès l'accueil.
- Mesuré en rendu logiciel. À confirmer par « Tester la fluidité » sur les vrais PC.

## 2026-12-24 · Tour 2 du skieur : murs, box, doubles saltos (sur la branche)
- **Immeubles** : on n'entre presque plus dedans depuis le toit du voisin ou le bord d'un toit (`tests/voisins.gd` : 317 entrées sur 1175 essais avant, 1 sur 1315 après, vers (-1745, 2442)). Contrepartie : on reste plus souvent poussé contre un mur, sur un toit ; T ramène sur la piste.
- **Box** : elles tanguent, il faut corriger un peu. **Doubles saltos et corks** : un reste de rotation à arrêter avec la touche inverse ; réglage `RESTE` dans `skier.gd` (saltos seuls, corks), en cours de mesure.
- **Aussi** : frein + flèche dosé (70 km/h : arrêt en 20 m), vrai virage récompensé en poudreuse plutôt que le frétillement, saut trop long mais droit rattrapé en vacillant, salto refusé visible sur le corps.
- Rien joué à la main. Figures extrêmes (2160, quadruples) à revérifier avant livraison.

## 2026-12-24 · Tour 1 de l'artiste (sur la branche)
- **Haute** : velours plus fin, facettes de poudreuse adoucies, vagues de vent, arêtes lointaines, parois en éclats, planches et reflets sur cabanes et gares, sapins plus vrais, nuages filés ; lumière moins bleue et neige moins brûlée (Moyenne aussi). Partout : chaussures de ski noires.
- Coût en Haute : au plus 2 à 3 %, dans le bruit. Une cinquantaine de contrôles repassés sur skieur et optimisation réunis. Rien vu en mouvement ; scintillement à surveiller.
- À reprendre au tour 2 : sillage en « cordes », paroi à l'ombre trop découpée, nuages en éventail, un bâtiment où l'on entre (-1475, 1559).

## 2026-12-24 · Tour 1 de l'optimisation (sur la branche)
- **Très légère** : 16 à 18 % de calcul en moins à quatre endroits, contours plus propres, 94 Mo de textures en moins. La montagne est peinte dans une petite image à part puis agrandie ; ombres des seuls rochers proches. Moyenne et Haute : même image, gain faible (3 à 7 %, proche du bruit de mesure).
- **Partout** : voile des fondus caché quand il ne sert pas, petite carte presque gratuite, plan compressé (première ouverture dans Godot : environ 30 s de plus, une seule fois). Synchro d'écran souple en Très légère et Légère : contre un blocage supposé à 30 images/s.
- Mesuré en rendu logiciel seulement : les 40 images/s chez l'ami ne sont pas prouvées. Contrôles de la version réunie en cours.

## 2026-12-24 · Tour 1 du skieur : virages, sauts, réceptions (sur la branche)
- **Glisse** : frein + flèche contourne vraiment (dévier de 15° à 70 km/h : 1,8 s avant, 0,5 s après) ; plus de creux dans les virages à 55 km/h.
- **Sauts** : Espace appuyé juste avant le sol prépare le saut suivant ; une réception réussie ne vacille presque plus ; une tape sur ↓ ne fait plus tomber ; 360 d'un petit saut préparé plus accessible ; à partir du deuxième salto, c'est au joueur de lâcher. La caméra encaisse la réception (15 cm au plus).
- Nouvel essai `tests/ressenti.gd` (débutant, moyen, bon joueur simulés). Rien joué à la main. Reste : médailles à recaler, box du snowpark impossible à rater, Double Cork 720 trop facile, tables noires à 86 km/h toujours en chute.

## 2026-12-24 · Haute plus belle, Très légère plus légère, skieurs qui s'écartent, caméra hors des murs (sur la branche)
- **Haute** : crépi, planches et coulures sur les façades, vitres qui reflètent le ciel, neige aux appuis ; pierre avec grain, fissures et lichen, neige des rochers modelée, soleil plus fin.
- **Très légère** : sièges lointains sans passagers et seulement à l'écran, têtes de pylônes et villages cachés coupés : 628 000 triangles avant, 456 000 à 500 000 après, sans différence visible. Mesuré en rendu logiciel seulement.
- **Autres skieurs** : ils contournent le joueur arrêté (`tests/croisement.gd` : 17 touchaient sur 18, 0 sur 22). **Caméra** : elle s'arrête devant les murs (`tests/camera.gd` : 0 image dedans sur 69 000).
- **Snowpark** : troisièmes sauts plus relevés, 0,2 à 0,3 s de vol en plus selon le calcul ; 0 chute sur 18 descentes du robot.
- Contrôles repassés sur la version réunie, sauvegardes, vraie souris et vraies touches compris. Connu : caméra de la ligne 5 dans un pylône pendant 2 images ; 7 rampes sur 46 demandent de l'élan.

## 2026-12-24 · Skier à plusieurs, première version (sur la branche)
- Menu « Skier à plusieurs » : inviter donne un code de huit signes, un ami le tape, et chacun voit skier les autres (jusqu'à 8) avec leur tenue, leur nom, leurs figures, sur les cartes aussi ; bouton « Retrouver ». `reseau.gd` : l'hôte relaie, 350 octets par pose, 20 fois par seconde ; rien de ce qui arrive n'est cru sans contrôle.
- Vérifié sur une seule machine, par de vrais paquets : `tests/reseau.gd` (3 joueurs, poses à 2 mm près, 21 500 paquets abîmés) et `tests/amis.gd` (le jeu entier). **Jamais essayé entre deux maisons** : dépend de la box (UPnP) ; certaines ne laisseront pas entrer, le jeu le dit.
- Pas encore : départ de course commun, collisions entre joueurs, voix.

## 2026-12-24 · Rampes de neige vers les toits, les gares et les câbles (sur la branche)
- 46 tremplins de neige non signalés (`data/rampes.json`), trouvés et essayés par `tests/rampes.gd` ; 27 à moins de 45 m d'une piste. Gardés seulement s'ils marchent au moins 5 fois sur 8 à 30-60 km/h (3 sur 8 pour gares et câbles, plus rares).
- Poudreuse : la mise en vitesse plus douce ne s'y applique presque plus (elle l'avait ralentie de 10 à 20 %).

## 2026-12-24 · Corps, bâtons, chutes ; bâtiments ; remontées : les trois derniers lots de la chasse réunis (sur la branche)
- **Corps** : schuss + saut + grab ne l'écrase plus ; genoux jamais pliés à l'envers ; bâtons plantés du bon côté et fixes au sol, jamais dans la neige ni à travers un ski. Envols en martelant Espace près des cailloux : 21 sur 201 avant, 0 sur 212. Essais `corps`, `planche`, `chutes`, `cailloux`. Reste : cheville trop pliée dans certains grabs, main à 11 cm du ski dans le Tail.
- **Bâtiments, quais, toits** : essais `batiments` et `batiments_depart`. Reste : 2 envols en chute contre un quai à 125 km/h, (706, 338) et (349, 778).
- **Remontées** : téléskis avec départ et arrivée, équilibre à tenir sur câbles et rails (`equilibre`), sièges qu'on rejoint sans saut. Reste : haut de la ligne 22, six quais inaccessibles par l'arrière.

## 2026-12-23 · Chasse aux bugs : trois lots réunis sur la branche (menus, figures, rochers et animaux)
- **Menus, plan, sauvegardes** : bruits du chrono et rappel « T » muets depuis le snowpark ; une coupure pendant l'écriture n'efface plus réglages, étoiles ou records (`GameMenu.lire` et `ecrire`) ; plan qui sautait en zoomant ; touche E pendant un slalom. Essais `etats`, `hasard`, `sauvegardes` (ce dernier efface `user://` : toujours un `XDG_DATA_HOME` à part).
- **Figures et snowpark** : 73 figures jusqu'au 2160, 28 exploits comptés à part, corks 15 % plus lents, flancs des tables qui ne lancent plus en l'air, demi-tour tout seul après une chute. Essais `parc_fou`, `apres_chute`, `figures_dures`. Le 2160 est surtout dur à trouver (4,75 s en l'air, falaise vers 4060, 6002), pas à exécuter.
- **Rochers, relief, animaux** : 20 000 cailloux poussaient vers le haut à toute hauteur (`rocks.gd`, `_sdf`) : 10 envols sur 274 sauts avant, 0 après ; un rocher ou un talus ne donne plus d'élan ; bouquetins, chamois, renards et lièvres refaits, sabots sur la neige (`betes.gd`, `make_betes.py`). Essais `nature`, `betes`.
- Contrôles communs à repasser sur la version réunie. Connu : rendu de secours OpenGL injouable, 4 sapins dans un toit, une box prise à contresens se traverse.

## 2026-12-23 · Sons : plus de métal ni de hurlement
- « Hurlements de chien » : une vraie rafale de vent qui chantait vers 400 Hz, dans le sapin frôlé et les vents. Métal des virages : un choc de métal mêlé au bâton planté. Refaits en neige seule ; vents débarrassés de leurs notes (`sans_chant`). `make_sounds.py nom…` ne refait que les sons nommés.
- Vérifié : plus aucune note qui dépasse (mesure), virages et tremplin réenregistrés dans le jeu. Le choc contre un rocher garde un peu de métal.

## 2026-12-23 · Liberté en l'air : rotations commandées, réception à plat (en cours de réunion)
- Demandé par l'utilisateur (super figure du télésiège du Clocheret, sol plat, impossible de se poser à plat). Cause : le corps piquait dans le sens de la chute. Les skis viennent maintenant à plat sur la neige où il va se poser ; salto possible depuis un siège ; touche tenue = on continue, touche inverse = il s'ouvre et attend ; hors salto, ↑ et ↓ penchent les spatules.
- `tests/libre.gd`, 18 sauts de 4 à 17 m depuis les sièges du Clocheret : écart des skis avec la neige au toucher, médiane 1° (54° avant), 17 posés. Pas joué au clavier.

## 2026-12-23 · Bosses, élan, arrêt, chrono Fond Blanc, skis de couleurs, qualité Haute (en cours de réunion)
- Neuf types de bosses selon la piste (`TYPES` et `BOSSES` dans `make_asperites.py`), jusqu'à 1,5 m ; godille à 37-47 km/h (50-61 avant), sauts en 180 par-dessus bien plus risqués ; élan 15 à 20 % plus lent à basse vitesse, vitesses de pointe inchangées ; arrêt complet jusqu'à 33° de pente en freinant.
- Chrono Fond Blanc : départ juste après le croisement avec Bois de l'Ours. Dix modèles de skis (`skis.gd`, menu Réglages). Qualité Haute : modelé de la neige, cristaux, sapins nuancés (`g_beau`).
- Reste : médailles à recaler, fluidité de Haute à mesurer.

## 2026-12-23 · Livraison : snowpark, télésièges montants, forêt au loin
- Les trois lots réunis sur `main`. Vérifié sur la version finale : 29 contrôles, 4 descentes et 5 slaloms automatiques (seule chute : le bâtiment en bas de Mont-Blanc à 130 km/h, déjà connue), images. Ombres de montagne et fond du plan recalculés pour le snowpark. Rien joué à la main.
- À reprendre par la chasse aux bugs : bord du quai de Mont-Blanc (-630, -631) qui fait dévier de 22° un skieur parti collé à lui.

## 2026-12-23 · Snowpark : plus d'élan, sauts plus hauts, six modules
- Deux plongeons raides pour prendre de la vitesse, lèvres plus hautes sur les neuf tables (1,4–3,7 m → 2,7–4,1 m), réceptions qui amortissent. Entre les premiers sauts et les rails : Rouleaux et Baleine (bleue), Hip et Dôme (rouge), Step-up et Spine (noire). `make_parc.py` est maintenant relançable.
- Robot sans Espace : premiers sauts 3 à 8 km/h plus vite ; temps en l'air par descente en hausse sur la bleue et la rouge, stable ou en hausse sur la noire ; 0 chute sur 18 descentes (2 avant). Troisièmes sauts : pas de gain, et jusqu'à 4 km/h de moins.
- Pas joué au clavier. La troisième table noire prise à plus de 80 km/h avec une figure finit en chute.

## 2026-12-23 · Forêt au loin plus large et plus dense
- Sapins lointains redessinés (`sapin_loin.gd`), élargis peu à peu avec la distance ; 66 000 sapins d'appoint visibles seulement au-delà de 305 m, jamais sur une piste ; ombre de sous-bois au loin. `Forest.DENSE` : 1 « un peu » (choisi), 2 « nettement », 0 sans. Pas d'appoint en Très légère.
- Coût mesuré en rendu logiciel (±5 %) : Haute −4 à +1 %, Très légère −1 à −7 %. Premier lancement : environ 2 s de plus, une seule fois.
- Vérifié après fusion : `clics`, `couloirs`, `defauts`, `charge`, images côte à côte. Pas vu en mouvement, ni sur une vraie carte graphique.

## 2026-12-23 · S'asseoir sur les télésièges qui montent
- On s'assoit en sautant sur un siège (à moins d'un mètre de côté ; presque sûr jusqu'à 30 km/h, environ 7 fois sur 10 à 50 en visant bien, quasi impossible à 60) ou en attendant sur un quai de neige sous la gare. Espace pour descendre, sortie toute seule en haut. Quais ajoutés sans qu'il l'ait demandé : `QUAIS := false` dans `station.gd` les retire. Figure « Télésiège » (49 en tout).
- Vérifié après fusion : `telesiege` (22 quais sur 22 à l'arrêt, 21 montées sur 23 finies proprement), `toits`, `sortie`, `parc`, `arriere`, `collection`. Pas essayé au clavier, fluidité pas mesurée.
- Reste : en haut de la ligne 3 un choc, en haut de la ligne 22 une chute contre un bâtiment si on ne touche à rien ; quai de six lignes dur à atteindre par l'arrière ; câble un peu trop bas sous certains pylônes.

## 2026-12-23 · Plus d'envol après une chute contre un bâtiment
- Signalé par l'utilisateur (250 km/h vers le ciel), reproduit à 199 km/h près de Combettes : pendant une chute, un corps passé sous le bord d'un toit était remonté d'un coup, et cette correction comptait comme de la vitesse. Remontée progressive, et une chute ne peut plus accélérer que par la pesanteur (`ragdoll.gd`).
- Vérifié avec `tests/envol.gd` : 608 essais dans ce coin, 0 envol (3 sur 424 avant) ; 1584 essais autour de 198 autres endroits, 0 envol. Chutes ordinaires inchangées (glisse médiane à 50 cm près). La plupart des bâtiments restent à essayer pendant la chasse aux bugs.

## 2026-12-23 · Plan fluide et noms dès l'ouverture
- Déplacer ou zoomer le plan coûte environ 1 ms de calcul par image (20 à 35 avant) : tracés et noms sont dessinés une fois sur deux feuilles qu'on fait glisser ; la montagne derrière n'est plus calculée.
- Première ouverture plus proche (4,6 m par pixel, toute la largeur du domaine) : 94 pistes sur 137 et les remontées y sont nommées, contre 8 noms de secteurs avant ; les plus grandes pistes le sont même tout dézoomé. Pictogrammes plus petits de loin. Vérifié : `carte`, `plan` (aucun chevauchement), `clics`, souris, images. Pas essayé sur son PC.

## 2026-12-23 · Livraison des retours du testeur
- Tous les lots ci-dessous réunis sur `main`. Vérifié sur la version finale : 21 contrôles, 4 descentes et 5 slaloms (une chute au bas de Mont-Blanc à 130 km/h, contre un bâtiment), images. Rien joué à la main.
- Aspérités : 2 à 5 petits envols de plus par kilomètre selon la piste ; aucun sur la ligne testée de Cachette et de Saint-Jacques.

## 2026-12-23 · Toutes les tenues libres
- Les 14 tenues sont ouvertes dès le départ (`Monde.FREE_WEAR`), à sa demande ; les annonces de tenues gagnées sont coupées, les masques se gagnent toujours. Vérifié : lancement, `collection`.

## 2026-12-23 · Fluidité, qualité « Très légère », neige sur la tenue
- Calcul par image mesuré en rendu logiciel : Haute −26 à −30 %, Moyenne −15 à −21 %, Légère −22 à −39 % ; « Très légère » 2 à 3 fois moins chère que l'ancienne Légère, choisie d'office sur puce intégrée et en version PC léger.
- Résolution automatique en Très légère et Légère (vise 42 images/s), limite d'images par seconde au choix (`aisance.gd`). Test de fluidité corrigé : l'ancien chiffre « processeur » était l'image la plus lente de la seconde.
- Haute : occlusion ambiante retirée, seule différence visible (neige un peu plus claire sous les sapins proches). Neige sur la tenue : plaques fixées au tissu, plus de points qui scintillent.
- Mesuré ensuite sur le PC de l'utilisateur (Haute, QHD) : +26 à +32 % d'images par seconde aux cinq endroits. Pas encore mesuré : le PC sans carte graphique du testeur. 40 images/s chez le testeur : plausible, pas garanti.

## 2026-12-23 · Médailles recalées
- Les 152 parcours refaits par les deux robots sur la nouvelle glisse et les nouvelles bosses : or −7 %, argent −12 %, bronze −20 % (médianes, hors forêt). Records du joueur gardés.
- Pas essayé par un humain. Le robot rapide ne finit pas toujours Crêtes et Varet (il rate un point et veut remonter) : sans effet en jeu.

## 2026-12-23 · Glisse et terrain (retours du testeur)
- Ski en arrière après un 180, sans retour automatique (`skier.switch`, `heading()`). Plus de virage tout seul (flottement et recalage à la réception retirés). Pas de 360 ni de salto sans vitesse ni vrai saut.
- Bosses : tout schuss, on tombe environ tous les 100 m ; en cadence, zéro chute et la descente la plus rapide. Séries de virages récompensées (points, collection).
- Terrain : bosses sur Crêtes et Tuffes, aspérités, 49 km de rebords, tremplins plus discrets (`tools/make_asperites.py`, nouveau format de `moguls.bin`).
- Vérifié : `arriere`, `parc`, `toits`, `collection`, images fixes. Pas essayé au clavier. Sauter en tenant la flèche d'un virage fait un 180 : à faire tester.

## 2026-12-23 · Toits, câbles et sièges
- On se pose sur les maisons, les gares, les câbles, les sièges et cabines qui descendent (mécanisme des rails du snowpark), et on en ressort. Six figures de plus dans la collection.
- Atteignables par un vrai saut : 363 maisons sur 1498, 72 tronçons de câble sur 920. Pas fait : sièges montants, perches de téléski.
- Vérifié : `toits`, `sortie`, `parc`, `collection`. Jamais joué à la main.

## 2026-12-23 · Plan, collection de figures, points et rangs
- Plan : pistes et noms dessinés par le jeu (`plan.gd`), de plus en plus précis en zoomant ; survol qui allume la piste. Damier d'arrivée seulement pour la piste en cours.
- 48 figures à collectionner, total de points gardé, 10 rangs qui débloquent tenues et masques (`figures.gd`, `main._gain`). Médailles durcies, à recaler une fois la nouvelle glisse fusionnée.
- Vérifié : clics, lancement, images du plan et des pages. Pas essayé : manette dans les nouvelles pages, aspect des nouvelles tenues.

## 2026-12-23 · Ralenti des figures
- Seulement sur les grosses figures lancées au snowpark, et léger (72 % de la vitesse au lieu de 36 %). Plus jamais dans la nature. Option renommée « Ralenti au snowpark ».
- Vérifié sans image : même salto au snowpark (0,72) et sur un tremplin en pleine nature (1,00). Livré avec les retours du testeur, en cours.

## 2026-12-23 · Naissance du dépôt « powder »
- Jeu repris de `random-stuff` avec tout son historique (`arcs-godot` → `jeu`, `arcs-ski` → `prototype-web`), renommé Powder.
- Versions Windows exportables (`jeu/tools/exporter.sh`), dont une pour PC sans carte graphique.
- Mémoire partagée entre conversations : `CLAUDE.md`, chantiers, journal, rappels automatiques.
- Vérifié : tests parc, defauts, clics, poudre sans erreur ; accueil et station en image. Pas essayé sur un vrai Windows.

## 2026-12-23 · Snowpark
- Trois lignes (bleue, rouge, noire), rails et box, score de passage, ralenti sur les grosses figures.

## 2026-12-23 · Skieur, monde ouvert, terrain agrandi
- Skieur refait en noir (tissu simulé dans Blender), sac à dos, quatre masques, caméra plus proche.
- 119 lieux, 624 étoiles, 8 itinéraires hors-piste, remontées utilisables, carnet.
- Terrain porté à 8 × 8 km : Aiguille Rouge, Arc 2000, Villaroger, haut d'Arc 1800.

## 2026-12-21 et 22 · Style, glisse, chrono
- Style à facettes, quatre lumières, forêts à quatre essences, sons refaits, collisions et chutes, bosses, couloirs, figures,
  poudreuse, chrono avec médailles et fantômes, deux tours d'optimisation.

## 2026-11-22 au 24 · Débuts
- Prototype dans le navigateur, puis passage à Godot.

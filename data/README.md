# Calibrations d'exemple et normes des sons

Trois calibrations (`claudel --calibrer`, voir la section « Calibration »
du README), une par époque de la poésie française. Une calibration ne vaut que
pour le corpus qui l'a produite : les z-scores se lisent par rapport à la norme
de ce corpus. Choisissez celle qui ressemble aux poèmes que vous comparez, ou
faites la vôtre.

| Fichier | Corpus | Unités | rimes (moy. ± é.-t.) | échos | insistances | rythme |
|---|---|---|---|---|---|---|
| `calibration.json` | **contemporaine** : auteurs nés depuis 1920 (revues en ligne 2012–2026, recueils) | 13 514 poèmes ou morceaux, 2 712 auteurs | 0.0355 ± 0.0202 | 0.0186 ± 0.0087 | 0.0968 ± 0.0969 | 0.0907 ± 0.0223 |
| `calibration_moderne.json` | **moderne** : vers libre d'auteurs nés de 1840 à 1919 | 4 929 poèmes ou morceaux, 216 auteurs | 0.0443 ± 0.0233 | 0.0176 ± 0.0076 | 0.0954 ± 0.0954 | 0.1019 ± 0.0228 |
| `calibration_classique.json` | **classique** : vers mesuré du domaine public (XVIe–XXe s.), théâtre compris | 43 607 poèmes ou morceaux, 562 auteurs | 0.0686 ± 0.0176 | 0.0196 ± 0.0059 | 0.0811 ± 0.0676 | 0.1102 ± 0.0205 |

`calibration.json` est celle qu'utilise `--calibration reference`
(`Claudel::Calibration.reference`).

Les trois se distinguent surtout par les rimes (0.036, 0.044, 0.069 : en vers
contemporain, les fins de groupe y pèsent 0.7 et compensent en partie l'absence
de rimes de fin de vers) ; les motifs rythmiques montent de la contemporaine
à la moderne puis à la classique (0.091, 0.102, 0.110 : lignes courtes et
retours de formules du vers libre moderne, mètre du vers mesuré). Échos de
syllabes et insistances varient peu d'une époque à l'autre, mais beaucoup plus
d'un poème à l'autre en vers libre (moderne et contemporain).

`normes_sons.json` n'est pas une calibration : ce sont les **normes de
fréquence des sons** des insistances (voir le README). Pour
chaque corpus de calibration, la part des syllabes dont la voyelle est
chaque son, ou dont l'attaque contient chaque consonne ; les corpus sont
moyennés à poids égaux (corpus mixte). Le fichier contient aussi la **loi nulle** : pour une
fenêtre de 3 à 40 syllabes, la moyenne et l'écart-type de la surprise que
donne le seul hasard, pour la meilleure voyelle, la meilleure consonne et
leur somme (4 000 fenêtres tirées selon les normes, tirage reproductible),
pour les `t_min` et `entrelacs` par défaut ; avec d'autres, elle est
recalculée au chargement.

Faites le 2026-12-30 avec scansion 5.3.2 et claudel 1.5.0, à deux retouches
près, venues le lendemain, qui déplacent les moyennes de 0,3 % au plus
(préfixe à trait d'union, deux parties d'une même forme : voir le CHANGELOG),
avec les accents de diction
(`--diction`) : un score à comparer avec elles se fait
avec `--diction` aussi. Elles valent pour la version de scansion
et les réglages par défaut des critères avec lesquels elles ont été faites (le
CLI avertit si les réglages diffèrent).

## Les corpus

Une calibration ne garde que des statistiques (moyenne, écart-type et centiles
de chaque critère, centiles du score, nombre d'unités, réglages ; la pente du
rythme sur la longueur des vers en vers libre, les deux classes de mètre en
classique) : les textes ne sont pas livrés. Toutes sont en mode `auto`, avec les réglages par défaut des critères.

Depuis le 2026-12-07, les trois viennent d'un même fonds : tous les poèmes en
vers réunis pour le projet, nettoyés (codages, numérisation, numéros, titres,
mentions et présentations des revues retirés), puis rangés par forme et par
génération. Le vers mesuré ou rimé du domaine public va en classique ; le vers
libre d'un auteur né de 1840 à 1919 en moderne ; celui d'un auteur né depuis
1920, ou dont l'année de naissance n'est pas connue (la plupart des poètes des
revues), en contemporain. Le vers mesuré et rimé d'un auteur encore protégé est
écarté des trois. Les poèmes ont de 4 à 200 vers ; les œuvres plus longues sont
coupées aux fins de strophes en morceaux d'au plus 200 vers, chacun comptant
pour une unité. Un poème présent dans deux sources compte une fois. Sans
plafond par auteur : les auteurs très représentés pèsent à proportion. Sans
traductions, sans prose ni versets, sans les *Calligrammes* d'Apollinaire
(typographie propre à chaque poème).

- **Contemporaine** (`calibration.json`, la référence) : 13 514 unités de
  2 712 auteurs : 9 272 poèmes de treize revues en ligne (2012–2026) et 4 242
  tirés de recueils et d'anthologies imprimés d'auteurs nés de 1920 à 1976.
- **Moderne** (`calibration_moderne.json`) : 4 929 unités de 216 auteurs nés
  de 1840 à 1919, du vers libre symboliste (Krysinska, Kahn, Laforgue,
  Apollinaire…) aux poètes de l'après-guerre. Sources : recueils et anthologies
  imprimés (3 238), [Wikisource](https://fr.wikisource.org) (CC BY-SA 4.0),
  le corpus [Malherbə](https://git.unicaen.fr/malherbe/corpus) et des revues en
  ligne qui les reprennent. Aucun auteur n'y dépasse 7 %.
- **Classique** (`calibration_classique.json`) : 43 607 unités de 562
  auteurs, XVIe–XXe siècles (pour l'essentiel 1650–1920) : le corpus Malherbə
  (CRISCO, université de Caen ; CC BY-NC-SA ; dépôt du 28 novembre 2026),
  33 673 unités, Wikisource, 9 329, et quelques anthologies et recueils
  imprimés. Le théâtre en vers y entre (7 367 morceaux : Corneille, Molière,
  Racine…), ainsi que les poèmes rimés sur des mètres mêlés d'auteurs nés
  avant le vers libre (La Fontaine).
- **Normes des sons** (`normes_sons.json`) : les trois corpus ci-dessus, à
  poids égaux. On peut en faire d'autres avec `script/normes_sons.rb` (voir le
  README, réglage `insistances: { normes: }`).

## Lecture comparée

Même poème, trois calibrations (score calibré, en écarts-types) :

| | contemporaine (référence) | moderne | classique |
|---|---|---|---|
| *dioptre4* (poème contemporain) | +0.68 | +0.65 | +0.58 |
| *Phèdre*, bloc 10 | +0.32 | +0.10 | −0.32 |
| *Châtiments*, poème 1 | +1.03 | +0.81 | +0.77 |
| *Les Châtiments* entiers | +0.66 | +0.43 | +0.24 |

La calibration classique lit chaque poème face à sa classe de mètre, vers
courts (moins de 10 syllabes de longueur médiane, 12 307 unités) ou longs
(31 300). *Phèdre* et *Les Châtiments* sont lus face aux vers longs, qui
riment moins souvent et ont plus de rythme que l'ensemble du corpus.

Face à la poésie contemporaine, *Les Châtiments* ressortent surtout plus denses
en rimes (z +1.68), puis en rythme (z +0.34) ; en échos de syllabes (z +0.03)
et en insistances (z −0.07), ils sont dans la moyenne. Pour comparer des
poèmes classiques entre eux, prenez la calibration classique.

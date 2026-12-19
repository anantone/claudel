# Calibrations d'exemple et normes des sons

Trois calibrations (`claudel --calibrer`, voir la section « Calibration »
du README), une par époque de la poésie française. Une calibration ne vaut que
pour le corpus qui l'a produite : les z-scores se lisent par rapport à la norme
de ce corpus. Choisissez celle qui ressemble aux poèmes que vous comparez, ou
faites la vôtre.

| Fichier | Corpus | Unités | rimes (moy. ± é.-t.) | échos | insistances | rythme |
|---|---|---|---|---|---|---|
| `calibration.json` | **contemporaine** : auteurs nés depuis 1920 (revues en ligne 2012–2026, recueils) | 13 564 poèmes ou morceaux, 2 712 auteurs | 0.0370 ± 0.0209 | 0.0150 ± 0.0085 | 0.0962 ± 0.0966 | 0.0870 ± 0.0271 |
| `calibration_moderne.json` | **moderne** : vers libre d'auteurs nés de 1840 à 1919 | 4 928 poèmes ou morceaux, 216 auteurs | 0.0459 ± 0.0237 | 0.0139 ± 0.0075 | 0.0953 ± 0.0958 | 0.0977 ± 0.0257 |
| `calibration_classique.json` | **classique** : vers mesuré du domaine public (XVIe–XXe s.), théâtre compris | 43 572 poèmes ou morceaux, 562 auteurs | 0.0695 ± 0.0176 | 0.0157 ± 0.0058 | 0.0795 ± 0.0675 | 0.1054 ± 0.0203 |

`calibration.json` est celle qu'utilise `--calibration reference`
(`Claudel::Calibration.reference`).

Les trois se distinguent surtout par les rimes (0.037, 0.046, 0.069 : en vers
contemporain, les fins de groupe y pèsent 0.7 et compensent en partie l'absence
de rimes de fin de vers) ; les motifs rythmiques montent de la contemporaine
à la moderne puis à la classique (0.087, 0.098, 0.105 : lignes courtes et retours de
formules du vers libre moderne, mètre du vers mesuré). Échos de syllabes et insistances varient peu d'une époque à l'autre,
mais beaucoup plus d'un poème à l'autre en vers libre (moderne et contemporain).

`normes_sons.json` n'est pas une calibration : ce sont les **normes de
fréquence des sons** des insistances (voir le README). Pour
chaque corpus de calibration, la part des syllabes dont la voyelle est
chaque son, ou dont l'attaque contient chaque consonne ; les corpus sont moyennés à poids
égaux (corpus mixte). Le fichier contient aussi la **loi nulle** : pour une
fenêtre de 3 à 40 syllabes, la moyenne et l'écart-type de la surprise que
donne le seul hasard, pour la meilleure voyelle, la meilleure consonne et
leur somme (400 fenêtres tirées selon les normes, tirage reproductible),
pour les `t_min` et `entrelacs` par défaut ; avec d'autres, elle est
recalculée au chargement.

Faites le 2026-12-14 avec scansion 4.11.0 et claudel 0.9.1, avec les
accents de diction (`--diction`) : un score à comparer avec elles se fait
avec `--diction` aussi. Elles valent pour la version de scansion
et les réglages par défaut des critères avec lesquels elles ont été faites (le
CLI avertit si les réglages diffèrent).

## Les corpus

Une calibration ne garde que des statistiques (moyenne et écart-type de chaque
critère, nombre d'unités, réglages) : les textes ne sont pas livrés. Toutes
sont en mode `auto`, avec les réglages par défaut des critères.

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

- **Contemporaine** (`calibration.json`, la référence) : 13 564 unités de
  2 712 auteurs : 9 317 poèmes de treize revues en ligne (2012–2026) et 4 247
  tirés de recueils et d'anthologies imprimés d'auteurs nés de 1920 à 1976.
- **Moderne** (`calibration_moderne.json`) : 4 928 unités de 216 auteurs nés
  de 1840 à 1919, du vers libre symboliste (Krysinska, Kahn, Laforgue,
  Apollinaire…) aux poètes de l'après-guerre. Sources : recueils et anthologies
  imprimés (3 237), [Wikisource](https://fr.wikisource.org) (CC BY-SA 4.0),
  le corpus [Malherbə](https://git.unicaen.fr/malherbe/corpus) et des revues en
  ligne qui les reprennent. Aucun auteur n'y dépasse 7 %.
- **Classique** (`calibration_classique.json`) : 43 572 unités de 562
  auteurs, XVIe–XXe siècles (pour l'essentiel 1650–1920) : le corpus Malherbə
  (CRISCO, université de Caen ; CC BY-NC-SA ; dépôt du 28 novembre 2026),
  33 650 unités, Wikisource, 9 053, et quelques anthologies et recueils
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
| *dioptre4* (poème contemporain) | +0.59 | +0.52 | +0.25 |
| *Phèdre*, bloc 10 | +0.46 | +0.16 | −0.36 |
| *Châtiments*, poème 1 | +1.20 | +0.95 | +0.64 |
| *Les Châtiments* entiers | +0.82 | +0.54 | +0.12 |

Face à la poésie contemporaine, *Les Châtiments* ressortent surtout plus denses
en rimes (z +1.60), puis en rythme (z +0.88) ; en échos de syllabes (z +0.05)
et en insistances (z −0.08), ils sont dans la moyenne. Pour comparer des poèmes classiques entre
eux, prenez la calibration classique.

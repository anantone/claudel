# Calibrations d'exemple et normes des sons

Trois calibrations (`claudel --calibrer`, voir la section « Calibration »
du README), une par époque de la poésie française. Une calibration ne vaut que
pour le corpus qui l'a produite : les z-scores se lisent par rapport à la norme
de ce corpus. Choisissez celle qui ressemble aux poèmes que vous comparez, ou
faites la vôtre.

| Fichier | Corpus | Unités | rimes (moy. ± é.-t.) | échos | insistances | rythme |
|---|---|---|---|---|---|---|
| `calibration.json` | **contemporaine** : trois revues en ligne (2012–2026) | 4 286 poèmes, 1 327 auteurs | 0.0384 ± 0.0235 | 0.0156 ± 0.0091 | 0.1038 ± 0.1165 | 0.0609 ± 0.0257 |
| `calibration_moderne.json` | **moderne** : vers libre du domaine public (1890–1928), Wikisource | 282 poèmes, 17 auteurs | 0.0569 ± 0.0241 | 0.0139 ± 0.0065 | 0.0982 ± 0.0819 | 0.0721 ± 0.0247 |
| `calibration_classique.json` | **classique** : poésie du corpus Malherbə (XVIIe–XXe s.) | 3 658 poèmes, 136 auteurs | 0.0724 ± 0.0264 | 0.0158 ± 0.0064 | 0.0868 ± 0.1014 | 0.0648 ± 0.0203 |

`calibration.json` est celle qu'utilise `--calibration reference`
(`Claudel::Calibration.reference`).

Les trois se distinguent surtout par les rimes (0.039, 0.057, 0.073 : en vers
contemporain, les fins de groupe y pèsent 0.7 et compensent en partie l'absence
de rimes de fin de vers) ; le vers libre moderne fait en plus davantage de
patterns rythmiques (0.072), avec ses lignes courtes et ses retours de
formules. Échos de syllabes et insistances varient peu d'une époque à l'autre,
mais beaucoup plus d'un poème à l'autre en contemporain.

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

Faites le 2026-12-04 avec les copies de travail de scansion (après 4.8.0 : césure, règle 3.6) et de claudel (après 0.8.1). Elles valent pour
la version de scansion et les réglages par défaut des critères avec lesquels
elles ont été faites (le CLI avertit si les réglages diffèrent).

## Les corpus

Une calibration ne garde que des statistiques (moyenne et écart-type de chaque
critère, nombre d'unités, réglages) : les textes ne sont pas livrés. Toutes
sont en mode `auto`, avec les réglages par défaut des critères.

- **Contemporaine** (`calibration.json`, la référence) : 4 286 poèmes de 1 327
  auteurs, mis en ligne de 2012 à 2026 dans trois revues qui choisissent leurs
  textes : [Lichen](https://www.lichen-poesie.com), [Recours au
  poème](https://www.recoursaupoeme.fr) (rubrique « Poèmes », sans les
  traductions) et [Ce qui reste](https://www.cequireste.fr). Les textes sont
  protégés ; ils ont été copiés pour la seule fouille de textes (art. L122-5-3
  du CPI), sans réserve de la part des sites. Retenus : les poèmes en vers que
  scansion lit comme contemporains (les poèmes mesurés et rimés sont écartés),
  de 4 à 200 vers, un poème paru dans deux revues compté une fois, 20 au plus
  par auteur.
- **Moderne** (`calibration_moderne.json`) : 282 poèmes de 17 auteurs publiés
  de 1890 à 1928, vers libre du domaine public transcrit sur
  [Wikisource](https://fr.wikisource.org) (CC BY-SA 4.0) : Krysinska, Kahn,
  Laforgue, Dujardin, Merrill, Jammes, Apollinaire, Segalen, Éluard, Picabia…
  Retenus : les poèmes que scansion lit en vers libre, de 4 à 200 lignes, 30
  au plus par auteur, sans *Calligrammes* d'Apollinaire (typographie propre à
  chaque poème). C'est surtout du vers libre symboliste (217 poèmes sur 282
  avant 1914) ; les poèmes de 1914–1928 ont déjà la densité des revues
  contemporaines.
- **Classique** (`calibration_classique.json`) : 3 658 poèmes de 136 auteurs,
  XVIIe–XXe siècles, tirés du corpus [Malherbə](https://git.unicaen.fr/malherbe/corpus)
  (CRISCO, université de Caen ; CC BY-NC-SA) : tous les poèmes de 4 à 200 vers,
  30 au plus par auteur, pour que les auteurs très représentés (Hugo : 13 % des
  vers du corpus) ne fassent pas la norme.
- **Normes des sons** (`normes_sons.json`) : les trois corpus ci-dessus, à
  poids égaux. On peut en faire d'autres avec `script/normes_sons.rb` (voir le
  README, réglage `insistances: { normes: }`).

## Lecture comparée

Même poème, trois calibrations (score calibré, en écarts-types) :

| | contemporaine (référence) | moderne | classique |
|---|---|---|---|
| *dioptre4* (poème contemporain) | +0.76 | +0.80 | +0.79 |
| *Phèdre*, bloc 10 | +0.24 | −0.17 | −0.32 |
| *Châtiments*, poème 1 | +1.04 | +0.73 | +0.69 |
| *Les Châtiments* entiers | +0.59 | +0.22 | +0.11 |

Face à la poésie contemporaine, *Les Châtiments* ressortent surtout plus denses
en rimes (z +1.36), moins en rythme (z +0.47) ; en échos de syllabes (z −0.02)
et en insistances (z −0.12), ils sont dans la moyenne. Pour comparer des poèmes classiques entre
eux, prenez la calibration classique.

# Calibrations d'exemple et normes des sons

Trois calibrations (`claudel --calibrer`, voir la section « Calibration »
du README), une par époque de la poésie française. Une calibration ne vaut que
pour le corpus qui l'a produite : les z-scores se lisent par rapport à la norme
de ce corpus. Choisissez celle qui ressemble aux poèmes que vous comparez, ou
faites la vôtre.

| Fichier | Corpus | Unités | rimes (moy. ± é.-t.) | échos | insistances | rythme |
|---|---|---|---|---|---|---|
| `calibration.json` | **contemporaine** : trois revues en ligne (2012–2026) | 4 428 poèmes, 1 412 auteurs | 0.0367 ± 0.0232 | 0.0155 ± 0.0093 | 0.0070 ± 0.0108 | 0.0708 ± 0.0275 |
| `calibration_moderne.json` | **moderne** : vers libre du domaine public (1890–1928), Wikisource | 304 poèmes, 17 auteurs | 0.0542 ± 0.0231 | 0.0139 ± 0.0066 | 0.0093 ± 0.0099 | 0.0818 ± 0.0276 |
| `calibration_classique.json` | **classique** : poésie du corpus Malherbə (XVIIe–XXe s.) | 3 658 poèmes, 136 auteurs | 0.0700 ± 0.0240 | 0.0156 ± 0.0063 | 0.0090 ± 0.0096 | 0.0707 ± 0.0267 |

`calibration.json` est celle qu'utilise `--calibration reference`
(`Claudel::Calibration.reference`).

Les trois se distinguent surtout par les rimes (0.037, 0.055, 0.071 : en vers
contemporain, les fins de groupe y pèsent 0.7 et compensent en partie l'absence
de rimes de fin de vers) ; le vers libre moderne fait en plus davantage de
patterns rythmiques (0.083), avec ses lignes courtes et ses retours de
formules. Échos de syllabes et insistances varient peu d'une époque à l'autre,
mais beaucoup plus d'un poème à l'autre en contemporain.

`normes_sons.json` n'est pas une calibration : ce sont les **normes de
fréquence des sons** des insistances (voir le README). Pour
chaque corpus de calibration, la part des syllabes dont la voyelle, ou la
première consonne d'attaque, est chaque son ; les corpus sont moyennés à poids
égaux (corpus mixte). Le fichier contient aussi la **loi nulle** : pour une
fenêtre de 3 à 40 syllabes, la moyenne et l'écart-type de la surprise que
donne le seul hasard (400 fenêtres tirées selon les normes, tirage
reproductible), pour le `t_min` par défaut ; avec un autre `t_min`, elle est
recalculée au chargement.

Faites le 2026-12-02 avec scansion 4.3.0 et claudel 0.5.0 (plus les changements non publiés). Elles valent pour
la version de scansion et les réglages par défaut des critères avec lesquels
elles ont été faites (le CLI avertit si les réglages diffèrent).

## Les corpus

Une calibration ne garde que des statistiques (moyenne et écart-type de chaque
critère, nombre d'unités, réglages) : les textes ne sont pas livrés. Toutes
sont en mode `auto`, avec les réglages par défaut des critères.

- **Contemporaine** (`calibration.json`, la référence) : 4 428 poèmes de 1 412
  auteurs, mis en ligne de 2012 à 2026 dans trois revues qui choisissent leurs
  textes : [Lichen](https://www.lichen-poesie.com), [Recours au
  poème](https://www.recoursaupoeme.fr) (rubrique « Poèmes », sans les
  traductions) et [Ce qui reste](https://www.cequireste.fr). Les textes sont
  protégés ; ils ont été copiés pour la seule fouille de textes (art. L122-5-3
  du CPI), sans réserve de la part des sites. Retenus : les poèmes en vers que
  scansion lit comme contemporains (les poèmes mesurés et rimés sont écartés),
  de 4 à 200 vers, un poème paru dans deux revues compté une fois, 20 au plus
  par auteur.
- **Moderne** (`calibration_moderne.json`) : 304 poèmes de 17 auteurs publiés
  de 1890 à 1928, vers libre du domaine public transcrit sur
  [Wikisource](https://fr.wikisource.org) (CC BY-SA 4.0) : Krysinska, Kahn,
  Laforgue, Dujardin, Merrill, Jammes, Apollinaire, Segalen, Éluard, Picabia…
  Retenus : les poèmes que scansion lit en vers libre, de 4 à 200 lignes, 30
  au plus par auteur. C'est surtout du vers libre symboliste (217 poèmes sur 304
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
| *dioptre4* (poème contemporain) | +0.75 | +0.70 | +0.65 |
| *Phèdre*, bloc 10 | −0.03 | −0.49 | −0.64 |
| *Châtiments*, poème 1 | +0.88 | +0.52 | +0.40 |
| *Les Châtiments* entiers | +0.77 | +0.40 | +0.27 |

Face à la poésie contemporaine, *Les Châtiments* ressortent surtout plus denses
en rimes (z +1.35) et en insistances (z +1.17), moins en échos de syllabes
(z +0.36) et en rythme (z +0.19). Pour comparer des poèmes classiques entre
eux, prenez la calibration classique.

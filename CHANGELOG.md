# Journal des modifications

## 0.7.0 (2026-12-03)

- **Patterns rythmiques : notés par mesures** (`Rythme.signature_mesures`, scansion 4.6) et non plus par groupes de sens. Une mesure va d'un accent de groupe au suivant ; le e posttonique ouvre la mesure suivante, sauf devant une ponctuation (Mazaleyrat : coupes enjambante et lyrique). Un seul niveau d'accent : les accents de mot ˌ ne coupent pas. La signature change pour 22 à 28 % des vers selon le corpus.
- **Un mot fonctionnel rime en fin de vers.** `ignorer_syllabes_fonctionnelles` ne vaut plus pour la dernière syllabe du vers, toujours accentuée : « ou tout comme » rime avec « la pomme », « or » avec « mort », « rien » avec « bien » (`Unites.syllabe_ignoree?`, pour les rimes et les échos ; dans le vers, rien ne change). Sur les corpus de calibration, 3 à 8 % des vers finissent sur un mot fonctionnel ; les rimes brutes moyennes montent de 3,3 à 4,3 %, les échos de 0,4 à 1,4 %.
- **Calibrations livrées et normes des sons refaites avec scansion 4.6.0** (`data/`). Moyennes par rapport à 0.6.2 : rythme −7,6 % (contemporaine), −8,9 % (moderne), −2,3 % (classique), par les mesures ; rimes +3,7 à +4,8 % et échos +0,3 à +1,6 %, par les mots fonctionnels en fin de vers ; insistances inchangées.
- Dépendance : `scansion ~> 4.6`.

## 0.6.2 (2026-12-03)

- **Calibrations livrées et normes des sons refaites avec scansion 4.5.0** (`data/`), qui lit davantage de nombres en chiffres (milliers groupés, décimaux, heures). Moyennes inchangées à 0,1 % près.
- Dépendance : `scansion ~> 4.5`.

## 0.6.1 (2026-12-03)

- **Calibrations livrées et normes des sons refaites avec scansion 4.4.0** (`data/`). Moyennes quasi inchangées (échos du corpus moderne : 0,0139 -> 0,0138) ; quelques centiles bougent davantage, aux extrémités surtout (jusqu'à 20 % pour un centile du score classique, 15 % pour l'insistance et le rythme du corpus moderne).
- Dépendance : `scansion ~> 4.4` (les calibrations valent pour la version de scansion avec laquelle elles ont été faites).

## 0.6.0 (2026-12-03)

- **Centiles.** `Calibration.ajuster` retient les centiles de chaque densité (`stats[critère][:centiles]`, 101 valeurs) et ceux du score calibré aux poids par défaut (`centiles_score`). `ResultatScore#criteres[critère][:centile]` et `ResultatScore#centile` disent « plus dense que N % du corpus » (nil sans centiles, ou, pour le score, si un poids a été changé). Les insistances ont un écart-type plus grand que leur moyenne : un z n'y dit pas la même chose qu'ailleurs, le rang si. Les centiles ne servent qu'à la lecture, le score combine toujours des z. Le CLI les affiche (`centile` par critère, « plus dense que N % du corpus » pour le score). Une ancienne calibration reste lisible, sans centiles. Calibrations livrées régénérées.
- **Apport de chaque vers** : `ResultatScore#par_vers` (`Claudel.par_vers`). Chaque paire d'écho ou de rime compte pour moitié à chacun de ses deux vers, une insistance ou un motif rythmique se partage entre ses vers ; par vers, la part du brut de chaque critère et la part du score. `--repetitions` les affiche (« apport par vers »).
- **Le rythme s'explique** : `PatternsRythmiques.expliquer` rend des `Motif` (vers réguliers, signature dominante reprise) dont les totaux font le score brut, comme les répétitions des autres critères. `--repetitions` les détaille. Score inchangé.
- `ResultatScore#criteres[critère][:poids_defaut]` : true si le poids n'a pas été donné en config.

## 0.5.0 (2026-12-01)

- **Rimes pauvres.** Une rime de la seule voyelle (« aimé »/« pensé », « ami »/« fini ») ne comptait pas : la forme d'une voyelle finale prend la consonne qui la précède (/me/, /se/), et deux attaques différentes ne se rencontraient jamais. Les rimes en -é, -i, -u, fréquentes en vers classique, valaient 0. En fin de vers, deux syllabes ouvertes de même voyelle et de formes différentes font désormais une rime pauvre, de valeur `valeur_rime_pauvre` (1.0, un phone ; `nil` ou 0 : ignorée), pondérée et rapprochée comme les autres (sa décroissance au-delà de 3 vers est deux fois plus rapide que celle d'une rime de 2 phones). Pas aux fins de groupe, où une voyelle commune est trop souvent le hasard, ni sur un e caduc. Même statut et même valeur en vers classique et contemporain (une rime pauvre reste une rime pauvre) : sur 300 poèmes par corpus, elles font 4 % du score des rimes en classique, 9 % en vers libre moderne, 16 % en contemporain. Échelle : pauvre 1, suffisante 2, riche 3, léonine 4 et plus. Nouveau `Rime.voyelle_finale`, `Repetition#pauvre` ; le rapport `--repetitions` les marque « rime pauvre ».
- **Rimes : un mot qui rime avec lui-même vaut ×`penalite_mot`** (0.1, comme aux échos ; aussi un mot dérivé, préfixe commun ≥ `longueur_racine_min`) : « chanté »/« chanté » valait 4, autant qu'une rime léonine ; c'est une reprise, pas une rime. « chanté »/« enchanté » garde 4.
- **Insistances : le score ne dépend plus de la coupe en vers.** Chaque vers ouvre une fenêtre élargie à `fenetre_min` syllabes ; avec des vers de 2 syllabes, ces fenêtres se recouvraient presque toutes et le même passage comptait plusieurs fois (« Que lire ? / Quelle ire ? / Qui leurre ? » : z +14, contre +4 pour le même texte en un vers). La fenêtre d'un vers de moins de `pas_min` syllabes (8) ne compte plus qu'en partie (syllabes / `pas_min`). Les vers de 8 syllabes et plus ne changent pas.
- **Échos : jeux de dérivation et procédés répétés.** Un mot préfixé de même racine (« armée »/« désarmée », « passé »/« surpassé », « code »/« décodé ») vaut ×`penalite_mot`, comme un mot répété (`Unites.meme_racine?` ; un préfixe d'une seule lettre ne compte pas : « rose »/« prose » reste un écho). Une même forme qui revient de proche en proche sature : la k-ième paire d'une chaîne vaut ×k^(−`saturation`) (0.5), la chaîne se rompant au-delà de 2·`proximite_lambda` phones (le préfixe « dé- » onze fois de suite comptait onze échos pleins). Le rapport `--repetitions` montre `sat×`.
- **Calibrer plus vite.** `--calibrer` répartit les poèmes sur tous les cœurs (`--jobs N`, nouveau `Claudel::Parallele`) ; `--analyses DOSSIER` garde les analyses de scansion sur disque (`Claudel::CacheAnalyses`), partagées avec `script/normes_sons.rb`, qui prend les mêmes options. Résultats identiques, octet pour octet ; normes des sons et trois calibrations en 3,5 min au lieu de 35 sur 12 cœurs. Nouveaux `Normes.comptes` et `Normes.construire_depuis_comptes`.
- **Fins de groupe : `Groupe#fin` de scansion.** Une lecture imposée peut couper un groupe avant le e final d'un mot (« ˈlɛ |-sə ») : la fin de groupe (positions des rimes) suit cette coupe. Demande scansion 4.2 (`Groupe#fin`) ; la coupe avant un e final, la version suivante.
- Calibrations livrées et normes des sons régénérées.

## 0.4.0 (2026-12-01)

- **Poids par défaut selon le régime.** En vers contemporain, rimes et échos de syllabes échangent leurs poids : `:rimes` 0.5, `:echos` 1.0 (insistances 0.5 et rythme 1.0 inchangés). La rime y est rare ; ce sont les échos libres qui font l'essentiel du son. Le vers classique garde rimes 1.0 et échos 0.5. Le défaut suit le régime du poème (`Analyse#regime`) ; un poids passé dans `config[:poids_criteres]` (ou `--poids`) l'emporte. `poids_par_defaut` d'un critère prend désormais le régime en argument. Les calibrations ne changent pas : les poids ne servent qu'à combiner les critères.

## 0.3.0 (2026-12-01)

- **Césure : celle de scansion, et seulement si un groupe s'y arrête.** La position « césure » des rimes (poids 0.7, vers classique) tombait au milieu de tout vers de longueur paire, quels que soient ses mots et ses groupes. Elle suit désormais `Scansion::Accents::CESURES` (après la 6e syllabe de l'alexandrin, la 4e de l'octosyllabe ; aucune ailleurs : décasyllabe, hexasyllabe…) et ne compte que si un groupe rythmique y finit : une césure traversée par un groupe ou tombée au milieu d'un mot n'est pas une position forte (la syllabe reste une fin de groupe si un groupe y finit, sinon rien). Calibrations livrées régénérées.

## 0.2.0 (2026-11-30)

- **Documentation recentrée sur l'utilisateur.** Les notes de conception (`docs/`), la fabrication des calibrations et la tâche `rake calibrations`, qui ne servaient qu'avec les corpus de développement, ne sont plus dans le gem. `data/README.md` dit seulement quels corpus sont derrière chaque calibration. `script/normes_sons.rb` est désormais livré, avec `script/split_corpus.rb`, pour faire ses propres normes des sons.
- **« Insistance » remplace « grappe ».** Le critère `:grappes` devient `:insistances` (réglages `insistances:` au lieu de `grappes:`), le module `Claudel::Grappes` devient `Claudel::Insistance` (`lib/claudel/insistance.rb`, `insistance/`), sa structure `Grappe` devient `Insistance::Cas`, le champ `Repetition#grappe` devient `#insistance`. Le mot dit à la fois la répétition et le « plus que prévu » que mesure la surprise. Les calibrations livrées ont leurs clés renommées (mêmes valeurs).
- **Échos sonores : trois critères au lieu de deux.** `repetition_generale` et `repetition_positionnelle` mêlaient les familles d'échos : les insistances de sons isolés faisaient l'essentiel des écarts du critère 1, les inversions n'y pesaient presque rien (< 1 %), et une syllabe répétée en fin de vers comptait à la fois comme syllabe et comme rime. Ils deviennent :
  - `:rimes` (poids 1.0) : les échos en position. Fin de vers 1.0 ; en vers classique, césure 0.7 et fin de groupe 0.4 ; en vers contemporain, pas de césure, et la fin de groupe, qui en tient lieu, 0.7 (`poids_positions_contemporain`) ;
  - `:echos` (poids 0.5) : les échos de syllabes hors position, avec la même forme que la rime (voyelle et ce qui suit) et la même valeur (phones communs à la fin des deux mots) ; une paire dont les deux syllabes sont en position est laissée aux rimes. Les inversions valent leur longueur, comme un écho de même longueur (plus de poids à part) ;
  - `:insistances` (poids 0.5) : les assonances et allitérations en insistances.

  Les rimes font ainsi la moitié des échos sonores, échos libres et insistances un quart chacun ; le rythme garde le poids des rimes. Réglages retirés : `poids_unites`, `phones_fonctionnels_intra_vers`. Le régime vient de `Analyse#regime` (scansion). Calibrations régénérées.
- **Rimes : de la voyelle à la fin, sans l'attaque.** La forme d'une position (critère 2) n'est plus la syllabe entière mais sa voyelle et ce qui la suit, avec la consonne d'appui d'une voyelle finale : « grisâtres »/« âtre » (/atʁ/), « amour »/« toujours » (/uʁ/), « blés »/« mêlés » (/le/) riment enfin ; seules les rimes riches étaient vues. Une paire vaut les phones communs à la fin des deux mots (« enchanté »/« chanté » : 4, « chanté »/« porté » : 2). Nouveau `lib/claudel/rime.rb`. La densité positionnelle double à peu près sur tous les corpus ; calibrations à régénérer.
- **Calibrations : une par époque.** `data/` livre trois calibrations :
  - `calibration.json`, **contemporaine**, la référence (`--calibration reference`, `Calibration.reference`) : 4 428 poèmes de 1 412 auteurs publiés de 2012 à 2026 dans trois revues en ligne (Lichen, Recours au poème, Ce qui reste), 20 au plus par auteur, doublons d'une revue à l'autre écartés. Le corpus reste dans le lab (textes protégés) ; seule la calibration est livrée. Elle remplace les 104 poèmes d'un seul auteur de `samples/`, qui ne sont plus livrés.
  - `calibration_moderne.json`, **moderne** : vers libre du domaine public, 304 poèmes de 17 auteurs (1890–1928, surtout symboliste), tirés de Wikisource par `lab/vers_libre/choisir.rb`.
  - `calibration_classique.json`, **classique** : poésie du corpus Malherbə (CRISCO, Caen ; CC BY-NC-SA), 3 658 poèmes de 4 à 200 vers, 30 au plus par auteur, 136 auteurs du XVIIe au XXe siècle.

  `calibration_chatiments.json` et `calibration_racine.json` sont retirées : les deux corpus sont dans Malherbə avec les mêmes densités, et les Châtiments faisaient une norme atypique. `rake calibrations` lit les listes de poèmes dans le lab (`CORPUS_DIR`, `MALHERBE_DIR`), s'arrête si l'une manque, et calcule les normes des sons sur les trois corpus ; `script/normes_sons.rb` prend `--liste FICHIER`. Les fichiers livrés sont à régénérer après les prochains changements de scansion (normes actuelles : vers libre moderne, poésie et théâtre de Malherbə).
- `Claudel.analyser(..., transcriptions:)` : lectures corrigées à la main par vers (voir scansion, lecture imposée).
- **registre** : `Claudel.analyser(lines, mode:, registre:)`, `Claudel.score(..., registre:)` et option CLI `--registre soutenu|parle` (scansion, 1.2 c ; `:soutenu` par défaut).
- **Grappes : fusion d'une fenêtre à la voisine.** Deux suites d'un même son qui se chevauchent dans deux fenêtres voisines se fondent si la réunion est au moins aussi surprenante, au lieu que la seconde soit écartée (nouveau `lib/claudel/grappes/selection.rb`) ; la loi nulle prend alors la longueur de la grappe fondue. dioptre4 : le /l/ de « soleil » rejoint la grappe « les alouettes … l'ombre le soleil » (×8 sur 15 syllabes, surprise 3.41). Moyenne du critère 1 : contemporain 0.0288 -> 0.0289, Châtiments 0.0315 -> 0.0324, Racine 0.0241 -> 0.0246 ; calibrations régénérées (avec aussi la diérèse du « ou » et le e interne après voyelle de scansion).
- **Inversions : consonnes échangées autour de la voyelle.** Une inversion n'est plus seulement une syllabe lue à l'envers : l'attaque et la coda s'échangent de part et d'autre de la voyelle, chaque groupe de consonnes gardant son ordre (« stèle » … « leste » : stɛl ↔ lɛst ; « entre » … « transis » : ɑ̃tʁ ↔ tʁɑ̃). Une syllabe suivie d'un e caduc donne aussi sa lecture prolongée des consonnes de celui-ci (« les-tes » : lɛs et lɛst). Nouvelle `Unites.echange_autour_voyelle`. dioptre4 gagne lɛst↔stɛl (total 2.40) ; moyenne du critère 1 sur les corpus +0,3 % à +0,8 % ; calibrations régénérées.
- **Noms en français** : constantes, classes, méthodes, membres, réglages et options passent en français, comme les commentaires, pour les relecteurs et utilisateurs francophones. Les scores ne changent pas (calibrations régénérées à l'identique, seules leurs clés changent). Principaux renommages :
  - `Claudel.analyze` -> `analyser`, `main` -> `lancer` ; `Claudel::Criteria` -> `Criteres` (`lib/claudel/criteres/`), `.all` -> `.tous`, `.key` -> `.cle`, `raw_score` -> `score_brut`, `explain` -> `expliquer`, `DEFAULTS` -> `DEFAUTS` ; `Units` / `Unit` -> `Unites` / `Unite` (`forme`, `vers`, `debut`, `fin`, `mot`, `lecture`).
  - `ScoreResult` -> `ResultatScore` (`vers`, `criteres`, `calibre` ; détail par critère `brut`, `densite`, `poids`, `centre_reduit`) ; `Calibration.fit` / `load` / `#save` / `#settings` -> `ajuster` / `charger` / `#sauvegarder` / `#reglages`, statistiques `moyenne` / `ecart_type`.
  - Réglages : `poids_criteres` (ex-`weights`), `poids_unites`, `poids_positions`, `proximite_a`, `proximite_lambda`, `penalite_mot`, `longueur_racine_min`, `ignorer_syllabes_fonctionnelles`, `phones_fonctionnels_intra_vers`, `phones_min`, `plateau_rime`, `lambda_rime`, `bonus_vers`, `bonus_recurrence`, `grappes: { valeur, debord, fenetre_min, poids_accent, poids_initiale, penalite_mot_fonctionnel, normes }`, `inversee: :longueur`.
  - CLI : `--moyenne`, `--poids`, `--regler`, `--calibrer` (ex-`--mean`, `--weights`, `--set`, `--calibrate`) ; `script/split_corpus.rb` : `--poemes`, `--blocs`, `--sans-titre`, `--exclure`, `--sortie`.
- **Critère 1 — assonance et allitération en grappes sonores** (`lib/claudel/grappes.rb`,
  `docs/proposition_grappes_sonores.md`). Le calcul par phones répétés dans
  tout le poème mesurait surtout l'éventail des sons employés. Une grappe est
  un son qui revient plus souvent que prévu dans la fenêtre d'un vers (avec
  la fin du précédent et le début du suivant) : surprise binomiale contre une
  norme de corpus mixte (`data/normes_sons.json`, nouveau), meilleure grappe
  de voyelle + meilleure de consonne par fenêtre, moins la surprise du seul
  hasard pour cette longueur ; +0.5 pour une syllabe accentuée ou un début
  de mot ; un mot répété dans une grappe vaut ×0.1, sauf un mot grammatical
  (`penalite_mot_fonctionnel`). Les phones passent à 0 dans `poids_unites` ;
  nouveaux réglages `grappes:` ; `expliquer`
  rend les grappes comme répétitions `:phone` sans paires, avec `grappe`
  (`Claudel::Grappes::Grappe`) ; `--repetitions` les affiche. Racine et Verlaine
  donnent leurs grappes, des phrases ordinaires aucune ; le
  critère 1 ne suit presque plus l'inventaire (R² 0.69 -> 0.14 sur les
  échantillons). Nouveau `script/normes_sons.rb`, appelé par
  `rake calibrations` ; calibrations régénérées. Pénalité de mot (`same_or_derived?`) déplacée
  dans `Claudel::Units`. Prototype retiré de `docs/`.
- **Correction — syllabes inversées** (critère 1, répétition générale).
  Chaque syllabe était renversée puis groupée par forme : deux syllabes
  identiques (« sœur » … « douceur ») comptaient aussi comme inversion
  (/ʁœs/, valeur 3, plus que la syllabe répétée elle-même à 1.5), tandis
  qu'une vraie inversion (« mire » … « rime », miʁ/ʁim) n'était jamais
  comptée. Sur les 104 samples, ces fausses inversions faisaient 8,5 % du
  brut de répétition générale ; 104 vraies inversions étaient ignorées.
  Désormais les deux sens d'une syllabe partagent une forme (`miʁ↔ʁim`,
  `Units::SEPARATEUR_INVERSION`), chaque occurrence porte son sens
  (`Unit#reading`), et seules comptent les paires consécutives qui
  changent de sens. Les syllabes palindromes n'ont pas d'inversée.
- Grappes sonores : une syllabe en schwa qui n'ouvre pas son mot (e caduc
  compté, « alouet-tes les-tes ») n'est plus une position. Les grappes ne
  dépendent plus des décisions d'e caduc de scansion : dioptre4 retrouve son
  /l/ ×7 (« les alouettes lestes mélangent l'œil l'ombre »), que les deux e
  comptés par la règle 1.2 b avaient fait passer sous le seuil. « le »,
  « de », « re- » restent des positions. De même, un e caduc ne donne plus
  ni syllabe répétée ni inversée (dioptre4 : « tə » ×5 ne compte plus).
- Les positions sonores (voyelle, attaque, début de mot, e caduc) et le
  découpage en phones viennent de scansion (`Analysis#sons`,
  `Scansion.phones_of`) au lieu d'être recalculés ici ; `Claudel::Phonemes`
  délègue. Le début de mot vient des tokens de scansion : un mot répété
  (« marchent marchent », « Lazare ! Lazare ! ») ouvre bien un nouveau mot
  (4 textes sur 264 changent un peu).
- Calibrations de `data/` et normes des sons régénérées après chaque
  changement de scansion (alignement, e caduc, groupes de sens) ; chiffres
  du README et de `data/README.md` mis à jour. Une calibration faite avec
  une version antérieure doit être refaite.

## 0.1.0 (2026-11-26)

- **Proximité en vers** pour la répétition positionnelle : poids plein
  jusqu'à 3 vers d'écart (`rhyme_plateau`, règle classique des deux
  couleurs : plates, croisées, embrassées, sonnet, ballade, terza rima
  intactes), puis décroissance `e^(−(Δv−3)/(λ·phones/2))`, `rhyme_lambda: 4.0`
  (une rime épaisse porte plus loin). Corrige le biais de longueur :
  corrélation densité positionnelle / nombre de vers +0.45 -> +0.09.
  `--repetitions` affiche `Δv` et `prox` par paire. `Claudel::Positions`
  extrait de la répétition positionnelle.
- La calibration enregistre les réglages effectifs, défauts compris : une
  calibration faite avant un changement de défaut est signalée.
- Calibrations d'exemple livrées dans `data/` : `calibration.json` (104
  poèmes contemporains ; `Claudel::Calibration.reference`,
  `--calibration reference`), `calibration_chatiments.json` (Hugo, 106
  poèmes), `calibration_racine.json` (Racine, 989 blocs de 20 vers).
  Provenance et découpage : `data/README.md` ; régénération :
  `bundle exec rake calibrations`.
- `script/split_corpus.rb` : prépare un corpus pour `--calibrate` (recueil
  d'un seul tenant coupé aux lignes vides, longs textes en blocs de N vers).
- README : section « Calibrer sur son propre corpus — en bref ».
- **Calibration** (`Claudel::Calibration`, optionnelle) : moyenne et
  écart-type de la densité de chaque critère sur un corpus ; avec
  `config: { calibration: }`, `Claudel.score` combine les densités
  centrées-réduites (`criteria[k][:standardized]`, `ScoreResult#calibrated`)
  et le score se lit en écarts-types. Sur les échantillons, chaque critère
  explique alors 1/3 de la variance du score (contre 55/23/22 %). CLI :
  `--calibrate cal.json` (corpus -> JSON) et `--calibration cal.json`
  (rapport avec z par critère ; avertit si les réglages diffèrent).
- Correctifs config : `proximite` calcule en flottants (un réglage entier
  comme `proximity_lambda: 60` ou `proximity_a: 2` ne bascule plus en
  division entière) ; `Criteria.merge_config` fusionne aussi les sous-hashes
  (`unit_weights`, `position_weights`) — surcharger une seule clé conserve les
  autres défauts au lieu de les mettre à 0 ou de planter.
- CLI réécrit avec `OptionParser` : `--help` ; option inconnue -> usage +
  exit 1 (n'est plus prise pour un fichier) ; sans argument -> usage (et non
  plus la version) ; `--mode=v --mode w` ne laisse plus `w` passer pour un
  fichier ; un fichier en échec (introuvable, illisible, dossier) est signalé
  sans interrompre les suivants, exit 1.
- Positionnel : une position dont la forme reste sous `min_phones` (syllabe
  d'un phone en début de vers) est ignorée ; `VerseContext` remplace les
  8 paramètres de `occurrence_at` (exception rubocop `ParameterLists` retirée).
- **API** : la clé d'un critère est `.key` (et non plus `.name`, qui masquait
  `Module#name`).
- Rapports `explain` : ex aequo départagés par type puis forme (ordre stable).
- Outillage : rubocop dans le Gemfile, `rake` lance specs + rubocop ; specs
  réparties en `criteria_spec`, `score_spec`, `cli_spec`.

- Repli `phone:` à 0 par défaut dans `unit_weights` de `repetition_generale` :
  un phone n'est valorisé que via sa classe (`voyelle:` 0.8, `consonne:` 0.5).
- CLI : nouvelles options `--weights k=w,k=w` et `--set clé=valeur`
  (notation pointée pour les réglages imbriqués, ex. `unit_weights.consonne=0.3`)
  pour régler la pondération sans code ; `--mean` affiche la moyenne des scores
  sur tous les fichiers (comparaison de corpus).
- `docs/references.md` : sources réunies pour la pondération (aesthetics
  empirique Menninghaus/Obermeier, vers libre et assonance, entropie du rythme).
- CLI : `--mode` validé via la liste de candidats d'OptionParser (message
  « invalid argument: --mode zzz » propre, les deux formes `--mode v` et
  `--mode=v`) ; `report_file` rescatte `StandardError` (plus seulement
  `SystemCallError`) avec `e.message` — un fichier qui plante ne stoppe plus
  les suivants.
- Revue de code : `--mode` validé (`Claudel::MODES`, usage + exit 1 si valeur
  invalide ou manquante — le nom de fichier n'est plus mangé comme mode) ;
  `ScoreResult#criteria` transporte désormais les répétitions détaillées
  (`repetitions:`), calculées une seule fois par `Claudel.score` — le CLI
  `--repetitions` ne recalcule plus ; spec affriquée multi-codepoints (U+0361),
  spec épinglant la récurrence sur la seule signature dominante ; README : table
  des réglages ; notes : limitation connue de l'heuristique mot dérivé
  (homophones « mer »/« mère » plein crédit, « comment »/« commencer » pénalisés).
- Distinction **assonance / allitération** au niveau phone : `Phonemes.vowel?`
  classe chaque phone (voyelle, nasales incluses ; glides = consonnes) ;
  `unit_weights` accepte `voyelle:` (0.8) et `consonne:` (0.5), avec `:phone`
  comme repli. Le rapport `--repetitions` étiquette `[voyelle …]`/`[consonne …]`.

- Échafaudage du gem (gemspec, Gemfile, Rakefile, `.rspec`, `bin/claudel`).
- `Claudel::Phonemes` : découpage des syllabes IPA en phones (1 phone = 1
  phone même sur plusieurs codepoints : voyelles nasales, affriquées).
- `Claudel::Units` : extraction des unités de répétition (phone, syllabe,
  syllabe inversée >= 2 phones) avec position absolue en phones et mot
  d'origine.
- `docs/notes_claudel.txt` : feuille de route et décisions sur les questions
  ouvertes (seuils, proximité, pondérations, normalisation).
- Registre `Claudel::Criteria` (poids configurables sans changer le code) et
  trois critères : `RepetitionGenerale` (k−1 répétitions, distance absolue en
  phones, pénalité même mot/dérivé), `RepetitionPositionnelle` (fin de vers /
  césure / fins de groupe, poids 1.0/0.7/0.5), `PatternsRythmiques`
  (signature + régularité par vers, récurrence des signatures).
- `Claudel.score` : score global de densité phonétique par poème (densités
  normalisées par le nombre total de phones, combinaison pondérée).
- CLI `claudel [--mode ...] [--repetitions] <fichier...>` : rapport par
  critère, et avec `--repetitions` le détail de chaque répétition identifiée.
- `explain` sur les deux critères de répétition (détail des paires :
  distance, proximité, pénalité de mot, contribution) ; `raw_score` s'appuie
  dessus.
- Correction : un vers sans syllabes (ex. « _13/11/2008_ » mal phonétisé) ne
  fait plus planter le critère positionnel.
- Mots fonctionnels (listes scansion, `Units.function_word?`) : les
  syllabes/inversées de mots fonctionnels sont ignorées (critère 1), les
  phones de mots fonctionnels ne comptent qu'en paire intra-vers (critère 1),
  et une rime/position portée par un mot fonctionnel est ignorée (critère 2).
  Flags : `drop_function_word_syllables`, `function_word_phones_intra_verse_only`.

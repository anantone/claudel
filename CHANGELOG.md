# Journal des modifications

## Non publié

- **Mesures du vers contemporain** (scansion, non publiée, règle 3.5 f à l'essai) : le e posttonique va à la mesure la plus courte, ce qui change la signature d'environ un vers contemporain sur huit et donc les motifs rythmiques. Rien ne change dans claudel ; les calibrations livrées datent d'avant et ne sont pas refaites tant que la règle est à l'essai.

## 1.5.0 (2027-01-01)

Le test du « même mot » (pénalité `penalite_mot` des rimes, des échos et des insistances) change sur trois points.

- **Calibrations et normes des sons refaites** (2026-12-30, scansion 5.3.2, accents de diction) avec les trois changements ci-dessous. Mêmes unités : contemporaine 13 514, moderne 4 929, classique 43 607 (vers courts 12 307, longs 31 300). Moyennes des rimes −1,0 %, −1,0 %, −0,9 % ; des échos +1,5 %, +1,2 %, +1,0 % ; des insistances 0, −0,1 %, −0,2 % ; soit 0,03 écart-type au plus ; rythme inchangé, normes des sons identiques. Une calibration faite avec une version d'avant ne connaît pas le réglage `penalite_compose` : la ligne de commande avertit, et il faut la refaire. Le poème d'exemple du README passe de +0.692 à +0.678 sur la référence. Le préfixe à trait d'union (« demi-jour », voir plus bas) est venu le lendemain : sur les 900 poèmes du domaine public ci-dessous il fait 21 paires de plus à ×0,7 sur 254 092 et change les densités moyennes de 0,04 % au plus ; les calibrations n'ont pas été refaites pour lui. Ni pour les deux parties d'une même forme (« Crois-moi », le même jour) : 19 paires à 0 sur les mêmes poèmes, échos −0,3 % en vers classique, moins de 0,05 % ailleurs. « Lecture comparée » du README des données et exemples du README sont refaits avec le code publié et scansion 5.3.2 (face à la référence : *Phèdre*, bloc 10, +0.32, était +0.34 ; les trois autres lignes à 0,02 près).

- **Un mot grammatical et un mot lexical ne sont jamais le même mot.** Quatre lettres en commun faisaient un seul mot de « dans » et « danse », de « mais » et « maison », de « comme » et « commence » : leur rime ou leur écho ne valait que ×0,1. Quand un seul des deux mots est grammatical (`Unites.mot_fonctionnel?`), ils sont maintenant deux mots (`Unites.identique_ou_derive?`). Deux formes qui ne diffèrent que par un accent sont séparées de même (« la »/« là », « sur »/« sûr »). Deux mots grammaticaux, ou deux mots lexicaux, se comparent comme avant.
- **Un mot et son composé : ×0,7, à la rime comme dans le vers** (nouveau réglage `penalite_compose`). Les échos tenaient pour un même mot tout mot qui en contenait un autre après 2 à 4 lettres quelconques (« raison »/« floraison » : ×0,1), et les rimes ne voyaient pas les composés (« raison »/« déraison » : rime entière). Rimes et échos ont maintenant trois niveaux (`Racines.facteur`) : le même mot ou un dérivé, ×`penalite_mot` ; un mot et son composé, ×`penalite_compose` (0,7 : l'effet est voulu, il compte, mais moins) ; tout autre couple en entier (« raison »/« floraison », « jour »/« toujours », « temps »/« printemps »). Un composé (`Racines.compose?`) commence par un préfixe d'une liste (`Racines::PREFIXES`), ou par « a », « ra » et une consonne doublée (« ap-porte », « rap-porte »), que suivent les `longueur_racine_min` premières lettres de l'autre mot ; le préfixe peut être soudé ou suivi d'un trait d'union (« jour »/« demi-jour », « bois »/« sous-bois », mais pas « bas »/« là-bas ») ; entre deux mots lexicaux seulement (« mais » ne fait plus de « jamais » son dérivé). La liste ne distingue pas un composé d'une rencontre (« vent »/« souvent », « main »/« demain ») : d'où un facteur proche de 1. Les insistances n'ont pas ce niveau. `Racines.meme_racine?` disparaît. « chanté »/« enchanté », l'exemple de rime riche de 0.5.0, est un composé : 4 × 0,7.
- **Un verbe suivi de pronoms se compare partie par partie.** scansion garde « voulez-vous », « aura-t-il », « dis-le-moi » d'un seul tenant : « vous » et « voulez-vous » passaient pour deux mots à la rime. Chaque syllabe d'un tel mot se compare maintenant par la partie où s'écrit sa voyelle, le verbe ou l'un des pronoms (`Claudel::PartiesMots`, d'après `Analyse#graphies` ; le « t » de « aura-t-il » va avec le pronom) : « vous » rime avec lui-même dans « voulez-vous » (×0,1), « aura-t-il » et « fera-t-il » ne sont plus le même mot pour l'écho de leurs verbes. Pronoms reconnus en fin de mot : je, tu, il, elle, on, nous, vous, ils, elles, ce, le, la, les, lui, leur, moi, toi, y, en, élidés ou non (« va-t'en »). Tout autre mot à trait d'union reste entier (« peut-être », « là-bas », « lui-même »). Entre deux parties d'une même forme (« crois » et « moi » d'un seul « Crois-moi »), une rime ou un écho ne compte pas : la langue les donne ensemble, le poète ne les a pas rapprochés (`PartiesMots.meme_forme?` : `facteur_mot` 0, et la paire ne prend pas de rang dans la chaîne des échos ; nouveau champ `debut_forme` des occurrences). Vaut pour les rimes, les échos, les inversions et les insistances, où chaque partie est un mot (un « moi » redit après deux verbes est un mot répété). Les rapports montrent toujours le mot entier : `mot` ne change pas, la partie comparée est dans le nouveau champ `partie` (`Unite`, occurrences des rimes et des échos, `Insistance::Emplacement`).
- Sur 900 poèmes du domaine public (Malherbə, Wikisource), face à 1.4.0 : rimes −0,8 % (vers classique) et −0,7 % (vers libre), échos +0,6 % et +0,8 %, insistances −0,2 % et 0 ; neuf scores sur dix bougent de moins de 0,06 et de 0,03 écart-type, le plus grand écart est de 0,27.

## 1.4.0 (2026-12-30)

- **Les mots grammaticaux comptent, mais moins** (`niveaux_mots`). « la », « dans », « qui » étaient ignorés par les rimes et les échos hors de la fin de vers ; ils se disent pourtant, et font écho. Ils valent maintenant 0,2 (`faible`) ; « pas » de la négation, « tout », « toute », « tous », « toutes » 0,7 (`leger`). « pas », « rien », « tout », « or », « son », « vers » valent 1 quand ils sont noms ou pronoms (« ses pas », « l'or », « tout est dit ») : une règle le lit sur les mots voisins, sans dépendance nouvelle. En fin de vers rien ne change, sauf « pas » de la négation, 0,7 (`pas_fin_de_vers`). Une paire vaut le plus faible de ses deux mots ; un mot faible ne défait ni ne sature l'écho de deux mots pleins qui l'entourent. Les insistances comptaient déjà ces mots : inchangées. Sur 320 poèmes, échos +24,6 %, rimes +0,4 %. Les niveaux viennent d'un lecteur, qui les a choisis.
- `ignorer_syllabes_fonctionnelles` vaut `false` par défaut (était `true`) ; `true` redonne exactement le calcul de 1.3.0.
- **Calibrations et normes des sons refaites** (2026-12-29, scansion 5.3.2, accents de diction). Mêmes unités : contemporaine 13 514, moderne 4 929, classique 43 607 (vers courts 12 307, longs 31 300 : un texte change de classe). Moyennes des échos +25,0 %, +28,7 %, +26,4 % (+0,44, +0,53, +0,70 écart-type) ; des rimes +0,5 %, +0,5 %, +0,2 % ; insistances et rythme inchangés. Une calibration faite avec une version d'avant n'a pas `niveaux_mots` : la ligne de commande avertit, et il faut la refaire, sinon les échos se lisent trop haut. Une fois recalibrés, les scores bougent peu : « Lecture comparée » du README des données, 0,05 au plus ; poème d'exemple du README +0.692 (était +0.710).

## 1.3.0 (2026-12-28)

- **Calibrations et normes des sons refaites** (2026-12-27, scansion 5.3.1, accents de diction) avec les trois changements ci-dessous. Mêmes unités : contemporaine 13 514, moderne 4 929, classique 43 607 (vers courts 12 308, longs 31 299). Moyennes des rimes −3,1 %, −2,8 %, −0,8 % ; des échos −2,7 %, −3,2 %, −2,6 % ; des insistances −0,6 %, −0,9 %, −0,4 % ; soit moins de 0,07 écart-type partout ; rythme inchangé. Une calibration faite avec une version d'avant ne connaît pas les deux réglages du e dit (`facteur_e_dit`, `facteur_echo_e_dit`) : la ligne de commande avertit, et il faut la refaire. « Lecture comparée » du README des données et exemples du README refaits (score du poème d'exemple +0.710, était +0.480 : ses rimes au e dit comptent).
- **Les mots se comparent sans leur élision.** scansion garde « l'amour » d'un seul tenant, et la pénalité de mot répété (`penalite_mot`) comparait les mots tels quels : « l'amour » et « amour » passaient pour deux mots (leur rime comptait en entier), « l'arbre » et « l'argent », ou « l'opacité » et « l'opalescence », pour un seul (l'article faisait deux des quatre lettres communes). `Unites.normaliser_mot` retire maintenant l'élision devant voyelle ou h (`l'`, `d'`, `j'`, `qu'`, `jusqu'`…, même double : « c'qu'il ») et ne distingue plus l'apostrophe droite de la courbe ; « m'sieur », « presqu'île » et « aujourd'hui » restent entiers. Vaut pour les rimes, les échos et les insistances. Sur 450 poèmes des trois corpus, un quart à peu près change de score, neuf sur dix de moins de 0,05 écart-type, un cas isolé d'un point ; en moyenne, rimes −0,5 à −1,7 %, échos −1,2 à +0,1 %, insistances −0,2 à −0,4 %.

- **« soir » ne rime plus avec « regard ».** La forme d'une rime ou d'un écho commençait à la voyelle, sans le w de « oi » : « soir » et « regard » donnaient tous deux /aʁ/, « étoile » et « égale » /al/, et « roi » faisait une rime pauvre avec « combat ». Le w fait maintenant partie de la voyelle (`Rime.forme`, `Rime.voyelle_finale`) : « soir » (/waʁ/) rime avec « miroir », « roi » avec « loi ». Les poètes les séparent : sur 900 poèmes classiques, parmi les fins de vers que l'ancienne forme disait pareilles, « oi » et « a » se mêlent dans 0,8 % des paires à trois vers d'écart au plus, contre 13,5 % des paires éloignées. Le j reste hors de la rime : « fière » rime avec « père ». Sur 450 poèmes des trois corpus, quatre sur dix changent de score, neuf sur dix de moins de 0,07 écart-type, 0,43 au plus ; rimes −0,7 à −2,1 %, échos −1,3 à −2,4 %.

- **La rime ne tient plus compte du e caduc prononcé.** Quand le e se dit, sa consonne passe à la syllabe suivante (« page » : /pa.ʒə/), et la rime s'arrêtait avant elle : « page » ne répondait pas à « voyagent », mais « passe » (/pa.sə/) rimait avec « pas », et « marche » avec « pars ». La rime se compare maintenant sans ce e (/aʒ/, /as/, /aʁʃ/). Une paire dont un seul mot a son e dit vaut ×0,7 (`facteur_e_dit`) ; deux mots pareils seulement avec le e dit font un écho, ×0,3 (`facteur_echo_e_dit`, « écho au e dit » dans le rapport ; `nil` ou 0 : ignoré). L'ordre vient d'un lecteur qui a jugé 24 paires ; les deux facteurs sont choisis. Une paire atténuée ne défait pas une rime pleine : entre « artificiel » et « ciel » en fin de vers, « étoiles » s'ajoute, sans s'interposer. Un vers qui finit sur un e dit a sa fin de vers à la syllabe d'avant (tous les « -lə » rimaient entre eux). Sur 450 poèmes, sept à neuf sur dix changent de score, neuf sur dix de moins de 0,07 écart-type, 0,21 au plus ; rimes +2,6 % (contemporains), +0,5 % (modernes), 0 % (classiques). Les occurrences des rimes ont `fin`, `e_dit`, `rime` et `ouverte`.

## 1.2.0 (2026-12-25)

- **Loi nulle des insistances : 4 000 tirages par longueur, au lieu de 400** (`Insistance::Normes::TIRAGES`). La loi nulle (surprise que donne le seul hasard dans une fenêtre de 3 à 40 syllabes) est tirée au sort selon les normes des sons, d'une graine fixe. Avec 400 fenêtres, ses moyennes portaient un bruit de 3 % (0,08 sur 2,6 à 12 syllabes), et le tirage entier changeait dès qu'une fréquence des normes bougeait ou qu'un son en sortait : le critère `:insistances` de tous les poèmes bougeait alors de quelques pour cent sans que rien ait changé. Vu en refaisant les normes pour scansion 5.3.0, qui n'a plus le son « ɐ » : entre deux tirages des mêmes normes, le rapport de deux poèmes passait de 0,50 à 0,69 (de 0,55 à 0,61 à 4 000 tirages), et la moyenne des insistances du corpus classique de 0.0825 à 0.0816. Une table prend 36 s au lieu de 4 : à la fabrication des normes (`script/normes_sons.rb`, nouvelle option `--tirages N` pour un essai), et au chargement pour qui règle `t_min` ou `entrelacs` autrement que le fichier de normes. `Normes.construire` et `construire_depuis_comptes` prennent `tirages:`.
- **Calibrations et normes des sons refaites pour scansion 5.3.0** (2026-12-25, textes préparés avec scansion 5.3.0, accents de diction), qui relit en français les mots qu'espeak-ng lisait à l'anglaise. Unités : contemporaine 13 514 (était 13 512), moderne 4 929 (4 943), classique 43 607 (43 590 ; vers courts 12 308, longs 31 299) : quelques textes changent de classement. Moyennes des insistances : 0.0974, 0.0963, 0.0816 (étaient 0.0967, 0.0956, 0.0798, avec une loi nulle à 400 tirages) ; rimes, échos et rythme à 0,0001 près. « Lecture comparée » du README des données et exemples du README refaits (score du poème d'exemple +0.480, était +0.483).
- Demande scansion 5.3 au moins (`~> 5.3`, était `~> 5.0`) : les calibrations livrées et les normes des sons sont faites avec ses lectures (mots relus en français, liaison d'un vers au suivant depuis 5.1). Avec une scansion plus ancienne, un poème serait lu autrement que les poèmes de sa calibration.
- Spec « phrases ordinaires » des insistances : la prose doit rester sous 0,7 fois le vers de Racine (était 0,6 ; le rapport est de 0,58 environ, trop près de la borne).

## 1.1.1 (2026-12-23)

- **Documentation et commentaires relus contre le code** : README, `data/README.md`, commentaires de `lib/` et des specs. Exemples du README refaits avec les normes des sons de 1.1.0 (score du poème d'exemple 0.05239, était 0.05235), moyenne de 104 poèmes corrigée, fichiers manquants ajoutés aux listes, anciens noms remplacés. Le protocole d'un critère ajouté dit qu'il lui faut une constante `DEFAUTS` : sans elle, un score avec une config lève `NameError`. Aucun score ne change.
- **Mots normalisés une fois.** `Unites.normaliser_mot` (casse et accents ôtés) et `Unites.mot_fonctionnel?` gardent leur réponse par mot, 50 000 mots au plus (`MEMO_MOTS_MAX`, puis tout est oublié) : les mêmes mots reviennent d'un vers et d'un poème à l'autre, et chaque critère les redemandait à chaque paire d'occurrences. Mêmes scores ; un score est environ 15 % plus court (poème de 68 vers). `normaliser_mot` rend une chaîne gelée.
- **Tests de présence retirés.** claudel demandait à scansion s'il connaissait les accents de diction, les échos de diction et le régime d'une analyse : toute scansion que le gemspec permet (`~> 5.0`) les connaît. `claudel --diction` n'a donc plus de message « cette version de scansion n'a pas d'accents de diction ». Mêmes scores.

## 1.1.0 (2026-12-22)

- **Normes par classe de mètre en vers classique.** Une calibration classique garde aussi les statistiques de deux classes de poèmes (`classes` : `courts`, `longs`, chacune `n` et `stats`), selon la longueur médiane des vers : moins de 10 syllabes (odes, chansons), 10 et plus (décasyllabe et alexandrin). `Calibration#centrer_reduire`, `#centile` et `#ecart_type` lisent un poème face à sa classe (`#stats_pour`, `Claudel::ClassesMetre`), et l'apport par vers suit. Sur le corpus classique entier (43 590 poèmes), les vers courts ont plus de rimes et d'insistances, les vers longs plus de rythme ; la corrélation du score avec la longueur des vers passe de −0,17 à −0,07, la part des poèmes de 7-8 syllabes dans les 10 % du haut de 14 % à 7 %, celle des alexandrins de 7 % à 10 % ; les classements bougent peu (corrélation 0,95, aucun poème de plus de 20 centiles). Il faut 30 poèmes au moins par classe. Une calibration sans `classes` se lit comme avant ; `FormeCalibration` les vérifie s'il y en a.
- Calibrations livrées et normes des sons refaites avec scansion 5.1.0 (liaison d'un vers au suivant), accents de diction compris, sur les textes préparés de nouveau ; mêmes nombres d'unités (13 512, 4 943, 43 590). Les moyennes bougent de moins de 0,01 écart-type ; la nouveauté est dans la classique, qui porte ses deux classes (`courts` 12 299 poèmes, `longs` 31 291). Le poème d'exemple du README passe de +0.482 à +0.483 sur la référence ; *Les Châtiments* entiers de +0.12 à +0.25 sur la classique, leur premier poème de +0.60 à +0.83 (`data/README.md`, « Lecture comparée »).
- Documentation : moyennes de la calibration de référence et score des *Châtiments* remis à jour dans le README, rythme moyen des trois corpus dans `data/README.md`.

## 1.0.0 (2026-12-22)

- Demande scansion 5 (`~> 5.0`, était `~> 4.11`) : liaison en -ant, emprunts en -ing, accents de diction en début de vers.
- Calibrations livrées refaites avec scansion 5.0.0, accents de diction compris, le rythme ajusté à la longueur des vers sauf en classique (n 13 512, 4 943, 43 590) ; normes des sons refaites.
- **Le rythme rapporté à la longueur des vers.** La densité des motifs rythmiques suit la longueur des vers : un vers n'est comparé qu'à lui-même, et un vers long a plus de mesures qui peuvent se répondre. Sur des échantillons des trois corpus (2026-12-19), poèmes en vers médians de moins de 6 syllabes : z de rythme −2,5 (classique), −1,3 (moderne), −1,1 (contemporain) ; octosyllabes classiques −0,6, alexandrins +0,4 ; vers libre de 15 syllabes et plus +1,3. Une calibration retient désormais, pour le rythme, la pente de la densité sur le logarithme de la longueur médiane des vers (`stats.motifs_rythmiques.ajustement_longueur` : `pente`, `log_moyen`), et ses moyenne, écart-type et centiles sont ceux de la densité ajustée ; il reste au plus 0,6 écart-type entre classes de longueur sur les échantillons. Il faut 30 poèmes au moins, de longueurs assez différentes (`Claudel::AjustementLongueur`). Une calibration sans ajustement (toutes celles d'avant, livrées comprises jusqu'à leur régénération) se lit comme avant. Les rimes, qui suivent la longueur en sens inverse, ne sont pas ajustées : leur densité est réelle. Une calibration de vers classique (plus de la moitié de ses poèmes de régime classique) n'ajuste pas le rythme : la longueur du vers y est le mètre, et le rythme brut y compense les rimes, plus denses en vers courts ; ajusté seul, il faisait pencher le score classique vers les vers courts (corrélation du score avec la longueur −0,04 → −0,36 sur un échantillon). `ResultatScore#regime` donne le régime du poème.
- `ResultatScore#longueur_vers` : longueur médiane des vers non vides, en syllabes (nil sans vers). `Calibration#centrer_reduire` et `#centile` prennent cette longueur en troisième argument, facultatif.
- `Claudel::FormeCalibration` vérifie `ajustement_longueur` s'il y en a un.

## 0.10.0 (2026-12-19)


- **Un poème sans aucun son n'a pas de score.** Vide, ou fait de ponctuation (« *** », « — »), il avait 0 sans calibration et, calibré, des densités nulles centrées-réduites : −2,1 écarts-types face à la calibration de référence, « plus dense que 0 % du corpus ». `ResultatScore#score` et `#centile` valent désormais `nil`, comme le z et le centile de chaque critère ; ses densités restent 0. La ligne de commande écrit « score de densité phonétique : aucun (poème sans son) », et `--moyenne` ne le compte pas. `Calibration.ajuster` les écartait déjà. Pour un code qui lit `result.score`, un `nil` possible.
- **Fichier de calibration vérifié au chargement** (`Calibration.charger`, `Claudel::FormeCalibration`) : `n` entier positif, `stats` non vide, une `moyenne` et un `ecart_type` (positif ou nul) finis par critère, des centiles s'il y en a (101 nombres croissants), `reglages` un objet. Un fichier mal formé lève `ArgumentError` « calibration invalide (…) : » avec ce qui ne va pas ; jusqu'ici il passait le chargement et chaque poème échouait (« undefined method 'positive?' for nil »), et un tableau JSON faisait planter `claudel --calibration`.
- Un critère ajouté (`Criteres.enregistrer`) dont le score brut est un entier garde une densité décimale (division entière jusqu'ici).
- Ligne de commande : `--analyses` sert aussi aux rapports (seulement à `--calibrer` jusqu'ici) ; `--jobs` sans `--calibrer` est signalé (les rapports se font en série) ; la médiane de `--moyenne` d'un nombre pair de fichiers est la moyenne des deux du milieu ; `--liste` ignore les espaces en fin de ligne ; `--regler` lit aussi « .5 » et « 1e-3 » ; `--calibrer` dit pourquoi il n'écrit rien quand aucun poème n'a pu être scoré.
- `script/normes_sons.rb` : un fichier en échec est signalé et laissé de côté (il arrêtait tout, ou faisait échouer un processus de `--jobs`), code de sortie 1 ; fichiers et listes lus en UTF-8 quelle que soit la locale.
- `script/split_corpus.rb` : sources lues en UTF-8 ; deux sources de même nom dans deux dossiers sont refusées (leurs unités s'écrasaient sans rien dire) ; `--poemes` et `--blocs` veulent un entier positif (`--blocs 0` échouait) ; avertit si le dossier de sortie contient déjà des unités.
- `rake avant_publication` : les specs aussi sous le gem scansion installé, celui qu'aura qui installe claudel (`SCANSION=publiee` : `spec/spec_helper.rb` ne prend plus la source voisine), avec sa version dans le bilan.
- Documentation : exemples du README refaits (rapport, `--repetitions`, bibliothèque), moyennes de la calibration de référence, `poids_diction` dans le tableau des réglages, options vérifiées à l'emploi d'une calibration (`--diction`, pas `--mode`) ; `data/README.md`, rythme moyen des trois corpus.
- Specs : plus d'avertissement de calibration dans la sortie des specs ; nouveaux cas pour ce qui précède, et un spec de `script/normes_sons.rb`.

## 0.9.2 (2026-12-14)

- **« Patterns rythmiques » devient « motifs rythmiques »**, le mot de la prosodie française. Le critère s'appelle `:motifs_rythmiques` (`result.criteres[:motifs_rythmiques]`, `poids_criteres`, `--poids motifs_rythmiques=…`), son module `Claudel::Criteres::MotifsRythmiques` (`lib/claudel/criteres/motifs_rythmiques.rb`), et la ligne de commande l'affiche « motifs rythmiques ». Les calibrations livrées portent la nouvelle clé ; leurs valeurs ne changent pas. L'ancien nom est encore accepté : `patterns_rythmiques` dans les poids et dans les statistiques d'une calibration (`Calibration.charger`, `Calibration.new`), et `Claudel::Criteres::PatternsRythmiques` reste un autre nom du module. Les clés du résultat, elles, changent : un code qui lit `result.criteres[:patterns_rythmiques]` doit lire `:motifs_rythmiques`.

## 0.9.1 (2026-12-14)

- **Calibrations livrées refaites avec les accents de diction** (`--diction`, scansion 4.11.0, règle 3.6), sur les textes préparés du 2026-12-13, les mêmes qu'en 0.9.0. Les calibrations de 0.9.0 avaient été faites juste avant l'arrivée de `--diction`, sans accents de diction : un score fait avec eux y lisait le rythme trop haut, d'environ 0,9 écart-type de la moyenne contemporaine. Unités : contemporaine 13 564, moderne 4 928, classique 43 572. Écarts aux moyennes de 0.9.0, en écarts-types de celles-ci : rythme +0,87 (contemporaine), +0,97 (moderne), +2,16 (classique) ; rimes, échos et insistances inchangés ; les normes des sons, refaites aussi, sont les mêmes à l'octet près. Le poème d'exemple du README passe de +0.796 à +0.590 sur la référence, avec `--diction` (rythme z +0.36 → −0.26) ; *Les Châtiments* entiers de +0.65 à +0.82 (`data/README.md`, « Lecture comparée »).
- **Les calibrations livrées attendent des scores faits avec les accents de diction.** Leurs réglages portent `diction: true` et `poids_diction` (`Calibration.reglages_de`) : la ligne de commande avertit qu'une calibration livrée « a été calculée avec d'autres réglages » quand on l'emploie sans `--diction`, et `Claudel.score` hors de `Scansion.avec_diction` la lit sans rien dire, le rythme alors trop bas. Pour retrouver les calibrations sans accents de diction, garder la 0.9.0.
- Dépendance : `scansion ~> 4.11` (`~> 4.10` jusqu'ici), la version avec laquelle les calibrations et les normes livrées sont faites et la première qui ait `Scansion.avec_diction` et `Rythme.echos_diction`. La 0.9.0 l'annonçait mais était parue avec `~> 4.10`.

## 0.9.0 (2026-12-14)

- **Calibrations livrées et normes des sons refaites avec scansion 4.11.0** (2026-12-14), sur les mêmes textes préparés de nouveau (contemporaine 13 564 unités, moderne 4 928, classique 43 572), sans accents de diction. Écarts aux moyennes du 2026-12-07, en écarts-types de celles-ci : insistances −0,08 (contemporaine et moderne) et −0,13 (classique), rythme +0,03 à +0,05, rimes et échos à 0,01 près. Le poème d'exemple du README passe de +0.808 à +0.796 sur la référence ; *Les Châtiments* entiers de +0.66 à +0.65 (`data/README.md`, « Lecture comparée »). À la publication, la dépendance passe à `scansion ~> 4.11`.
- **`--diction` : scorer et calibrer avec les accents de diction** (scansion, règle 3.6, à l'essai). `claudel --diction` lance tout dans `Scansion.avec_diction`, processus de `--jobs` compris ; `script/normes_sons.rb --diction` de même. Dans ce bloc, les réglages d'une calibration (`Calibration.reglages_de`) portent `diction: true` et `poids_diction` : une calibration faite avec les ˌ ne correspond pas à un score fait sans, ni l'inverse. Sans les ˌ, rien ne change : les calibrations d'avant correspondent toujours. La clé de `CacheAnalyses` distingue les analyses faites avec. Les calibrations livrées restent faites sans. Sur 150 poèmes contemporains, la moyenne du rythme monte de 0,90 écart-type avec les ˌ ; les autres critères et les normes des sons ne bougent pas.
- **Échos de diction comptés en entier** (à l'essai). Une répétition qu'un accent de diction crée avec la mesure d'un autre groupe (« et là, | ˌju-gerions-nous | si souvent » : 2 + (1 + 3) + 3, le 3 de la coupe répond au groupe suivant) compte en entier : `Scansion::Rythme.echos_diction` s'ajoute, au poids 1 − `poids_diction`, au motif de vers des mesures fines. Ce vers passe de 0,6 à 2. Les répétitions entre les parties d'un même groupe gardent le poids `poids_diction`, comme une paire 2 | 2, trop facile à obtenir en coupant : un écho a des mesures de 3 syllabes ou plus (`Scansion::Rythme::ECHO_TAILLE_MIN`). Sur les 311 vers avec ˌ des lectures corrigées, 46 gagnent un écho ; régularité moyenne 1,91 -> 2,12 (2,84 en comptant les 2 | 2, qui faisaient 159 des 207 paires).
- **Accents de diction (scansion, règle 3.6, à l'essai) comptés en partie dans le rythme.** Quand une analyse porte des accents de diction ˌ, `patterns_rythmiques` se compte deux fois : sur les mesures des groupes (poids 1 − `poids_diction`) et sur les mesures fines, où les ˌ coupent aussi (`poids_diction`, 0,3, provisoire). Un groupe de 4 lu 2 + 2 rapporte ainsi un peu plus que lu d'un tenant. Sans accent de diction (hors `Scansion.avec_diction`), rien ne change ; `poids_diction` ne compte pas dans la comparaison des réglages d'une calibration. `Motif#diction` marque les motifs des seules mesures fines.
- **Césure 7//7 du vers de 14** (scansion, non publiée) : en vers classique, la 7e syllabe d'un vers de 14 est une césure (0.7) quand un groupe rythmique s'y arrête, comme 6//6 et 4//4. En vers contemporain, elle reste une fin de groupe, qui pèse déjà 0.7 : les réglages et les calibrations livrées ne changent pas. À la publication, la dépendance passe à la version de scansion qui porte cette césure.

## 0.8.3 (2026-12-07)

- Dépendance : `scansion ~> 4.10` (`~> 4.7` jusqu'ici), la version avec laquelle les calibrations et les normes livrées sont faites : une scansion plus ancienne lit autrement des vers qu'elles ont comptés.
- **Calibrations livrées et normes des sons refaites, avec scansion 4.10.0, sur un même fonds de poèmes rangés par forme et par génération.** Les textes sont d'abord nettoyés (codages, numérisation, numéros, titres, mentions et présentations des revues). Classique : le vers mesuré ou rimé du domaine public, théâtre compris (corpus Malherbə, Wikisource), 43 571 unités de 562 auteurs (27 789 de 175 en 0.8.2). Moderne : le vers libre d'auteurs nés de 1840 à 1919, 4 928 unités de 216 auteurs (574 de 17 ; jusqu'ici le vers libre du domaine public de 1890 à 1928, sans les *Calligrammes* toujours). Contemporaine : le vers libre d'auteurs nés depuis 1920 ou d'âge inconnu (diverses revues en ligne 2012–2026, recueils), 13 571 unités de 2 714 auteurs (4 480 de 1 327). Écarts aux moyennes de 0.8.2, en écarts-types de 0.8.2 : rimes de la moderne −0.52 (0.0576 → 0.0458 : elle ne se limite plus au symbolisme), rimes de la classique −0.13, rythme de la contemporaine +0.11, le reste à moins de 0.07. Le poème d'exemple du README passe de +0.761 à +0.808 sur la référence ; *Les Châtiments* entiers de +0.77 à +0.66 ; *Phèdre*, bloc 10, de −0.16 à +0.03 sur la moderne (`data/README.md`, « Lecture comparée »).

## 0.8.2 (2026-12-07)

- **Calibrations livrées et normes des sons refaites sur des corpus élargis, sans plafond par auteur.** Classique : tout le corpus Malherbə dans son état de novembre 2026, 27 789 unités de 175 auteurs (3 658 poèmes de 136 auteurs avant), les poèmes de plus de 200 vers entrant par morceaux d'au plus 200 vers coupés aux fins de strophes. Moderne : 574 poèmes (282 avant). Contemporaine : 4 480 poèmes (4 286 avant). Les moyennes bougent de moins de 3,2 % ; les écarts-types de la classique se resserrent (rimes 0.0265 → 0.0187, insistances 0.1015 → 0.0725) : un même poème y a des z plus grands en valeur absolue.
- **Ruby 3.3 au minimum** (3.1 jusqu'ici). Ruby 3.1 et 3.2 ne sont plus maintenus (fins de vie en mars 2025 et avril 2026), et les specs ne tournaient que sous Ruby 3.4 et 4.0. Ruby 3.3 est la plus ancienne branche encore maintenue, et celle de Debian 13 et d'Ubuntu 26.04. Sous 3.3, 3.4 et 4.0 : mêmes résultats des specs, et le même rapport, à l'octet près, sur trois poèmes. Sous Ruby 3.1 ou 3.2, la version 0.8.1 reste installable.
- `--liste FICHIER` (CLI) : les poèmes à lire, un chemin par ligne, en plus de ceux de la ligne de commande. Un corpus de dizaines de milliers de fichiers dépasse la taille permise d'une ligne de commande.
- `--nombres tous` (CLI), `nombres: :tous` (`Claudel.analyser`, `Claudel.score`, `CacheAnalyses#analyser`) : lit tous les nombres écrits en chiffres, pour un poème tapé par son auteur (`Scansion.avec_nombres`). Sans l'option rien ne change : la lecture prudente de scansion, où un appel de note, une année, le jour d'une date et le 0 restent muets. `nombres: nil` (défaut) garde la lecture en cours, celle d'un `Scansion.avec_nombres` autour de l'appel. Le cache `--analyses` distingue les deux lectures ; la clé d'une analyse en lecture prudente est celle d'avant.
- **Poème hors de portée : refusé avant d'être scandé** (CLI). Le rapport d'un fichier et `--calibrer` vérifient la portée à la lecture du fichier (`lire_poeme`), et non plus après la scansion, qui fait l'essentiel du temps ; mêmes poèmes refusés, mêmes messages. Un poème écarté par `--calibrer` n'entre plus dans le cache `--analyses`. `Claudel.score(vers)` le faisait déjà ; `Claudel.analyser` ne vérifie toujours rien (README, « Hors de portée »).
- **Réglages vérifiés** (`Claudel::Reglages`, `Claudel::ReglageInvalide`, une `ArgumentError`). `Claudel.score`, `Calibration.ajuster` et la ligne de commande refusent un réglage inconnu (faute de frappe, réglage d'une version passée comme `poids_unites`) ou d'un autre genre que son défaut ; jusqu'ici le premier était ignoré et le second changeait le score sans rien dire (`proximite_lambda: 'soixante'` donnait un autre score). Le message nomme le réglage, ce qui était attendu et, pour une clé inconnue, les réglages connus. `nil` ne désactive que les réglages que leur critère déclare (`DESACTIVABLES` : `valeur_rime_pauvre`, `lambda_rime`, `pas_min`) ; un poids de critère est positif ou nul ; `calibration` est une `Claudel::Calibration`. Sur la ligne de commande c'est une erreur d'usage (code 1) avant la lecture du premier fichier, et `--regler clé=nil` donne `nil`. Un critère ajouté par `Criteres.enregistrer` fait connaître ses réglages par sa constante `DEFAUTS`.
- **Surface publique resserrée.** Le module `Claudel` n'expose plus que `analyser`, `score` et `lancer` (53 méthodes de module jusqu'ici). La ligne de commande passe dans `Claudel::CLI`, dont seuls `lancer` et `analyser_arguments` sont publics ; les étapes du score (`combiner`, `details_criteres`, `centrer_reduire`, `par_vers`…) deviennent privées : l'apport de chaque vers se lit dans `ResultatScore#par_vers`. `Claudel::MODES` et `Claudel::REGISTRES` deviennent `Claudel::CLI::MODES` et `Claudel::CLI::REGISTRES`. Aucun résultat ne change.
- `Claudel.score` refuse autre chose qu'une liste de vers ou d'analyses (`ArgumentError`) au lieu d'échouer sur une `NoMethodError`.
- **Modules imbriqués triés.** 49 méthodes de module qui ne servaient qu'à leur propre module deviennent privées (une liste `private_class_method` en fin de module : `Calibration`, `Unites`, `Parallele`, `Positions`, `Inversions`, `Racines`, `Insistance` et ses sous-modules, les critères). Restent publiques : l'API (README, « Architecture »), dont le registre `Criteres` et le protocole d'un critère (`cle`, `poids_par_defaut`, `score_brut`, `expliquer`) ; deux méthodes d'outillage (`PatternsRythmiques.scores_vers`, `recurrence`) ; et 48 méthodes internes qu'un autre module du gem ou les specs appellent par leur nom. Ces dernières portent l'étiquette `@private`, comme les modules entièrement internes (`Racines`, `Chaines`, `Rime`, `Positions`, `Inversions`, `Insistance::Richesse`, `Selection`, `Statistiques`, `Poids`, `Fenetres`, `Analyse`) : la documentation générée ne montre plus que l'API et l'outillage. `spec/surface_spec.rb` épingle la liste, module par module : une méthode publique ajoutée le fait échouer. Aucun résultat ne change (vérifié à l'identique sur 836 analyses de poèmes).
- Specs : trois poèmes entiers du domaine public (`spec/fixtures/poemes` : Verlaine, Baudelaire, Rimbaud) scorés par toute la chaîne (`spec/poemes_spec.rb`), sans fichier hors du gem ni valeur attendue gardée ; ils vérifient des propriétés du résultat, vraies quelles que soient les calibrations livrées.
- `rake avant_publication` : specs, les mêmes specs sous chaque autre Ruby installé avec rbenv que le gemspec accepte (le plus récent de chaque version mineure ; refus si le plancher du gemspec n'est pas installé ; aussi seule : `rake autres_ruby`), RuboCop, état du dépôt et du journal, puis le paquet construit, installé et essayé dans un dossier temporaire, hors du dépôt et de Bundler (version, rapport d'un poème, le même en locale C, calibration livrée, `require`). Ne publie rien.
- **Lecture en UTF-8 quelle que soit la locale.** Hors d'une locale UTF-8 (`LANG=C` : cron, service, conteneur nu), Ruby lit les fichiers en US-ASCII : la ligne de commande refusait tout poème accentué (« invalid byte sequence in US-ASCII ») et `Claudel.score` échouait en chargeant les normes des sons, écrites en API. Les poèmes, les listes de `--liste`, les normes et les calibrations sont maintenant lus en UTF-8 ; même rapport et même score qu'en locale UTF-8 (`spec/locale_spec.rb`, dans un sous-processus en locale C). Un fichier qui n'est pas de l'UTF-8 valide est refusé avec le numéro de la ligne fautive, au lieu du message de Ruby. Les deux scripts de `script/` lisent encore selon la locale.
- Gemspec : `bug_tracker_uri` (les tickets du dépôt GitHub, comme les trois autres gems).
- RuboCop : `Metrics/ModuleLength` à 105 lignes, pour la liste des méthodes privées de chaque module.

## 0.8.1 (2026-12-04)

Aucun score ne change : mêmes répétitions, mêmes valeurs qu'en 0.8.0 (vérifié à l'identique sur 832 analyses de poèmes, classiques et contemporains). Les calibrations livrées restent valables.

- **Score quatre à cinq fois plus rapide.** Le filtre des mots répétés de 0.8.0 (`Fenetres#sans_mots_repetes`) comparait chaque position d'une fenêtre à tous les mots déjà vus, en normalisant les deux mots à chaque fois (Unicode, casse, pluriel) : plus de la moitié du temps d'un score. La forme d'un mot (`Insistance.forme_mot`) n'est plus calculée qu'une fois par poème, et les mots vus sont comptés par forme. Poème de 70 vers : `Claudel.score` de 0,47 s à 0,08 s.
- **Poèmes très répétitifs : plus de temps quadratique.** Un refrain repris de vers en vers fond ses insistances de proche en proche en une seule, de centaines d'occurrences ; leur richesse (`Richesse.toutes`), leur pénalité de mot (`Insistance::Poids`) et leurs essais (`Selection.essais`) se comptent désormais en une passe. Deux cents fois le même vers : de plus de 20 s à 0,6 s.
- Les critères lisent les phones dans `Analyse#sons` (`Phonemes.nombre`), que scansion 4.8 ne calcule qu'une fois par vers, et les échos n'extraient plus que les unités inversées (`Claudel::Inversions`) au lieu d'une unité par phone et par syllabe.
- La mémoire des surprises binomiales (`Statistiques.surprise`) est bornée (`MEMO_MAX`) : un serveur qui dure ne grossit plus sans fin.
- `data/README.md` : chiffres du paragraphe de comparaison accordés au tableau.
- **Licence : GNU AGPL, version 3 ou ultérieure**, à partir de cette version (`LICENSE`, gemspec `AGPL-3.0-or-later`), comme scansion 4.8.0. Les versions jusqu'à 0.8.0 restent sous licence MIT.

## 0.8.0 (2026-12-04)

- **Insistances : plusieurs dans une même fenêtre.** Une fenêtre se compare toujours au hasard par sa meilleure voyelle et sa meilleure consonne, la loi nulle comptée une fois ; chaque autre insistance de la fenêtre (une deuxième allitération, une deuxième assonance) ajoute ce qui dépasse la loi nulle de sa position seule (`Normes.table_nulle` : `paire`, `voyelle`, `consonne`). Compter toutes les insistances contre la seule loi nulle de la paire faisait passer la prose (le hasard donne une suite faible de plus par fenêtre de 16 syllabes) ; une loi nulle de toutes les insistances effaçait Racine et Verlaine. La part d'une candidate prise par une fenêtre voisine va à l'insistance qui l'a prise (`:dans`) : « Si mystérieux / De tes traîtres yeux, / Brillant à travers… » (/t/ ×6) passe, quand *L'Invitation au voyage* n'avait aucune insistance.
- **Insistances : deux suites entrelacées ne se diluent pas** (réglage `entrelacs`, 2.0) : les occurrences d'une suite d'au moins cette surprise ne sont pas des essais pour les autres sons (« les alouettes lestes », /l/ et /t/ alternés). Les suites plus faibles, que le hasard fait partout, ne retirent rien.
- **Insistances : la norme du corpus seule.** La fréquence attendue d'un son ne mêle plus sa fréquence dans le poème (réglage `alpha` retiré) : un son qui revient dans tout le poème, sa signature, gardait moins de crédit là où il se resserre (le /l/ de dioptre4 : 0.07 → 0.52). Les mots fonctionnels sont déjà dans la norme, faite de poèmes ; une phrase ordinaire en garde un peu (une norme de prose serait plus juste).
- **Insistances : toutes les consonnes de l'attaque** (`Emplacement#consonnes`) : /bl/ compte pour /b/ et pour /l/, « vesprée » (vɛ.spʁe) a son /p/ ; une syllabe est un essai pour chaque consonne, et la norme d'une consonne est la part des syllabes qui la contiennent. La coda ne compte pas : elle rendait /l/ et /ʁ/ trop attendus. Ronsard, « pourpre … point perdu … vesprée … plis … pourprée » : une insistance en /p/ ×7, au lieu de deux de 3.
- **Insistances : fenêtres sur plusieurs vers courts.** Les syllabes prises de chaque côté d'un vers viennent d'autant de vers voisins qu'il faut, et une fenêtre a au moins 20 syllabes (`fenetre_min`, 16 avant) : en vers de 5 et 7, « senteurs » et « splendeur », à trois vers l'un de l'autre, sont dans une même fenêtre. Deux suites d'un même son qui se chevauchent d'une fenêtre à l'autre font toujours une insistance ; la surprise reste celle de la plus forte si la réunion l'est moins.
- **Insistances : richesse** (réglage `poids_richesse`, 0.25 ; `Insistance::Richesse`) : une occurrence pèse ×(1 + 0.25) par partie de syllabe partagée avec une autre occurrence, hors le son lui-même, comme une rime riche : pour une assonance la coda et l'attaque (« fleurs / senteurs » : /œʁ/ ; « odeurs / splendeur » : /dœʁ/), pour une allitération la voyelle et la coda.
- **Insistances : la consonne d'un e caduc compte.** Une syllabe en e caduc (« traî-tres », « alouet-tes ») était écartée entière ; elle est désormais une position de consonne (`Insistance.position?`) : la consonne se prononce que l'e tombe ou non. Elle ne compte ni pour les voyelles ni dans la longueur des fenêtres (`debord`, `fenetre_min`, `pas_min`, loi nulle : syllabes hors e caducs, comme avant) ; les normes divisent les consonnes par leurs propres positions. Quand scansion fait tomber l'e, la consonne passe en coda de la syllabe précédente et, comme toute coda, ne compte pas (« pourpre au » lu puʁpʁ.o).
- **Insistances : un mot répété ne fait pas d'allitération.** Dans une fenêtre, les syllabes d'un mot qui répète un mot précédent (même mot, au pluriel près : `Insistance.meme_mot?`) ne comptent ni comme occurrences ni comme essais (`Fenetres#sans_mots_repetes`, aussi pour les insistances fondues) ; avant, seul leur poids baissait (×0.1) et la surprise les comptait toutes (« Sa maman son papa / ses mamans / ses papas… » : /p/ surprise 17,8). Un dérivé reste, au poids ×0.1 (« pourpre … pourprée »). Un mot grammatical peut revenir une fois par fenêtre (« qui … qui »), aucune dans une suite qui n'est faite que de mots grammaticaux (« sa son ses sans »).
- **Insistances : deux syllabes d'un même mot ne sont pas un mot répété** (`Emplacement#id_mot`) : les deux /t/ de « traîtres » gardent leur poids ; la pénalité ×`penalite_mot` reste pour un mot qui revient.
- **Patterns rythmiques : les vers courts comptent en partie** (`pas_min`, 6 syllabes). Le score de régularité d'un vers et chaque reprise de la signature dominante sont multipliés par min(1, syllabes / `pas_min`). Un poème d'un mot par vers reprenait partout la signature [1], un poème en vers de deux syllabes partout [2], et tous deux faisaient un rythme record (z +9 et +4,5 face à la calibration contemporaine ; désormais vers 0) : c'est la coupe qui revenait, pas une cadence. Comme pour les insistances, le score suit la longueur du texte, pas sa coupe en vers. `pas_min: 0` rend l'ancien calcul.
- **Insistances : une lettre isolée n'est pas une position** (`Insistance.lettre_isolee?`) : un mot d'une seule lettre qui n'est pas un mot français (« a », « à », « y », « ô », « o », « ù » le sont ; une élision « l’ » n'en est pas une), épelé plutôt que dit. Des colonnes de lettres (« j j j / u u u ») faisaient des insistances record (z +14 ; désormais sous 0).
- **Poèmes hors de portée : refusés, avec la raison** (`Claudel::Portee`, `Claudel::HorsDePortee`, une `ArgumentError`). Un poème en mots soudés (au moins 3 mots de 16 lettres ou plus, la moitié des mots au moins) n'a plus de score : `Claudel.score` lève l'erreur, avec un message qui dit pourquoi. Sur les corpus de calibration, deux poèmes passent la barre ; le suivant est à 31 % de mots longs, un poème ordinaire sous 5 %. `--calibrer` écarte ces poèmes sans échouer.
- Corpus des calibrations livrées : les poèmes dont au moins 15 % des lignes sont dans une autre langue (58, bilingues pour la plupart) écartés de la contemporaine : scansion ne lit que le français ; de même les annonces de livrets d'une revue (82 : quelques vers cités et des mentions d'illustrateur) ; et *Calligrammes* d'Apollinaire en entier de la moderne (typographie propre à chaque poème).
- Calibrations livrées et normes des sons refaites (contemporaine 4 286 poèmes, moderne 282). Par rapport aux calibrations d'avant ces changements : rythme −7,5 % (contemporaine), −3,1 % (moderne), −2,7 % (classique) ; rimes et échos à 2 % près. Les insistances, refaites, ont une autre échelle : moyennes 0,0069 → 0,104 (contemporaine), 0,0095 → 0,098 (moderne), 0,0090 → 0,087 (classique) ; les calibrations d'avant ne valent plus pour elles.
- Dépendance : `scansion ~> 4.7` (calibrations et normes faites avec scansion 4.7.0).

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
  - `calibration.json`, **contemporaine**, la référence (`--calibration reference`, `Calibration.reference`) : 4 428 poèmes de 1 412 auteurs publiés de 2012 à 2026 dans diverses revues en ligne, 20 au plus par auteur, doublons d'une revue à l'autre écartés. Seule la calibration est livrée. Elle remplace les 104 poèmes d'un seul auteur de `samples/`, qui ne sont plus livrés.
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

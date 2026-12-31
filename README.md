# claudel

**claudel** tente de **quantifier certaines des données produites par le gem
[**scansion**](https://rubygems.org/gems/scansion)**, afin de **modéliser
numériquement** des notions comme la **densité phonétique** d'un poème
(pour l'instant — d'autres notions pourront suivre).

scansion produit les **caractéristiques mesurables** du vers : syllabes IPA et
compte, groupes rythmiques, accents de phrase (ˈ) et de mot (ˌ), césure,
signature rythmique (`Scansion::Rythme` : tailles des mesures, d'un accent
au suivant, score de régularité), temps et mesures.

À partir de ces caractéristiques, claudel calcule un **score global de
« densité phonétique » par poème**, combinaison pondérée de plusieurs
critères : les échos sonores (rimes et rimes internes, échos de syllabes,
assonances et allitérations) et les motifs rythmiques. Les poids et les
réglages par défaut sont des points de départ : tous se règlent (voir
« Pondération configurable »).

## Prérequis et installation

- Ruby >= 3.3 (essayé sous 3.3, 3.4 et 4.0)
- le gem **scansion** (`~> 5.3`), qui phonétise par espeak-ng (gem
  `phonemizer_ffi`) : espeak-ng et sa bibliothèque `libespeak-ng` doivent
  être installés sur le système (`apt install espeak-ng libespeak-ng-dev`,
  `brew install espeak-ng`)
- des poèmes en UTF-8 : ils sont lus ainsi quelle que soit la locale du
  système, et un fichier dans un autre encodage est refusé, avec le numéro
  de la ligne fautive

```sh
gem install claudel
```

Depuis les sources (développement contre la source locale de scansion) :

```sh
git clone <ce dépôt> && cd claudel
bundle install   # Gemfile : gem 'scansion', path: '../scansion'
```

## Calibrer sur son propre corpus — en bref

Sans calibration, le score mélange des critères d'échelles différentes ;
calibré, il se lit en écarts-types par rapport à **un corpus de votre
choix** (0 = poème moyen du corpus). Détails :
[Calibration sur un corpus](#calibration-sur-un-corpus).

1. **Un fichier par poème** (un vers par ligne, lignes vides ignorées) :
   ```sh
   claudel --calibrer ma_cal.json corpus/*.txt
   ```
   Si le corpus n'est pas déjà découpé ainsi, `script/split_corpus.rb`
   (dans les sources, ou `gem contents claudel | grep split_corpus`) le
   prépare : `--poemes N` coupe un recueil d'un seul tenant aux suites d'au
   moins N lignes vides, `--blocs N` découpe de longs textes (théâtre…)
   en blocs de N vers ; `--sans-titre`, `--exclure REGEX`. Exemple :
   ```sh
   ruby script/split_corpus.rb --blocs 20 --sans-titre -o /tmp/unites pieces/*.txt
   claudel --calibrer ma_cal.json /tmp/unites/*.txt
   ```
2. **Scorer avec cette calibration** — avec les mêmes options qu'au
   calibrage. Le CLI avertit si les réglages (`--regler`) ou les accents
   de diction (`--diction`) diffèrent ; il ne vérifie pas `--mode`,
   `--registre` ni `--nombres` : gardez-les aussi. Les poids (`--poids`)
   sont libres :
   ```sh
   claudel --calibration ma_cal.json poeme.txt
   ```

Conseils : une centaine d'unités au moins, de taille comparable aux poèmes
que vous scorerez (un texte de 1 500 vers d'un bloc écrase l'écart-type) ;
recalibrez après une mise à jour de claudel ou de scansion. Trois
calibrations d'exemple sont livrées dans `data/` ([`data/README.md`](data/README.md)).

Si vous avez tapé vous-même vos poèmes et qu'ils portent des nombres en
chiffres (« en 1852 », « il reste 0 jour »), ajoutez `--nombres tous` aux
deux commandes : sans l'option, claudel les lit avec prudence, comme dans un
texte récolté, et en laisse certains muets (voir [l'outil de rapport](#outil-de-rapport-cli)).

## Utilisation comme bibliothèque

```ruby
require 'claudel' # charge scansion + Claudel

lines = File.readlines('dioptre4.txt', chomp: true).map(&:strip).reject(&:empty?)
result = Claudel.score(lines, mode: :contemporain)
# mode : :auto (défaut, détection du régime), :classique ou :contemporain
# nombres: :tous lit tous les nombres écrits en chiffres (poème tapé par son
# auteur) ; par défaut, la lecture prudente de scansion (textes récoltés)

result.score         # => 0.05706  score global de densité phonétique
result.total_phones  # => 339      longueur du poème en phones (normalisation)
result.vers          # => 17
result.criteres      # => { rimes: { brut: 22.251, densite: 0.06564, poids: 0.5 }, ... }
result.par_vers      # => [{ criteres: { rimes: 0.76, echos: 0.16, ... }, valeur: 0.0005 }, ...]
```

Un poème sans aucun son (vide, ou fait de ponctuation : « *** ») n'a pas de
score : `result.score` vaut `nil`, calibré ou non, comme les z et les
centiles ; ses densités valent 0.

`result.par_vers` dit ce que chaque vers apporte : chaque paire d'un écho ou
d'une rime compte pour moitié à chacun de ses deux vers ; une insistance, ou
un motif rythmique, se partage entre ses vers. `criteres` donne la part du
score brut de chaque critère (la somme sur les vers redonne le brut) ;
`valeur`, la part du score dans son unité (sans calibration, les valeurs des
vers font le score). Chaque critère expose aussi le détail de son score
(`result.criteres[:rimes][:repetitions]`, `.expliquer`) : répétitions pour
les échos sonores, motifs (`MotifsRythmiques::Motif` : vers réguliers,
signature dominante reprise) pour le rythme.

`Claudel.score` accepte aussi un poème déjà analysé
(`Array<Scansion::Accents::Analyse>`, voir `Claudel.analyser(lines, mode:,
registre:, nombres:)`).

### Pondération configurable

Chaque critère a un poids par défaut, réglable via `config[:poids_criteres]`,
et ses propres réglages (voir `DEFAUTS` dans `lib/claudel/criteres/*.rb`).
Récapitulatif des réglages et de leur rôle :

| Clé de config | Défaut | Rôle |
|---|---|---|
| `poids_criteres: { <critère>: w }` | rimes 1.0, echos 0.5, insistances 0.5, motifs_rythmiques 1.0 ; en vers contemporain, rimes 0.5 et echos 1.0 | poids relatif de chaque critère dans le score global : en vers classique, les rimes font la moitié des échos sonores, échos libres et insistances un quart chacun, et le rythme pèse autant que les rimes ; en vers contemporain, où la rime est rare, rimes et échos libres échangent leurs poids (le défaut suit le régime du poème ; un poids donné l'emporte) |
| `insistances: { valeur:, debord:, fenetre_min:, pas_min:, t_min:, z0:, entrelacs:, poids_richesse:, poids_accent:, poids_initiale:, penalite_mot_fonctionnel:, normes: }` | `4.0 / 3 / 20 / 8 / 1.0 / 0.5 / 2.0 / 0.25 / 0.5 / 0.5 / false / nil` | critère `:insistances` (voir plus bas) : poids d'un point de surprise ; fenêtre = vers + `debord` syllabes de chaque voisin, au moins `fenetre_min`, prises sur autant de vers qu'il faut ; la fenêtre d'un vers de moins de `pas_min` syllabes ne compte qu'en partie (syllabes / `pas_min`), pour que le score ne dépende pas de la coupe en vers ; surprise minimale d'une insistance ; écarts-types de la loi nulle retranchés ; surprise d'une suite dont les occurrences ne sont pas des essais pour un autre son (insistances entrelacées) ; poids ajouté à une occurrence par partie de syllabe partagée avec une autre (richesse) ; bonus d'une occurrence accentuée / en début de mot ; pénalité de mot répété aussi pour les mots grammaticaux (par défaut, « qui … qui » n'est pas pénalisé) ; fichier de normes (défaut `data/normes_sons.json` ; `script/normes_sons.rb` en fait un sur vos corpus) ; `valeur: 0` désactive les insistances |
| `proximite_a`, `proximite_lambda` | 2.0, 40.0 | courbe de proximité des échos `proximité(d) = (d/(d+a))·e^(−d/λ)` en phones |
| `saturation` | 0.5 | échos : la k-ième paire d'une chaîne proche de même forme vaut ×k^(−saturation) (un préfixe répété devient un procédé) ; 0 = aucune |
| `penalite_mot`, `longueur_racine_min` | 0.1, 4 | rimes, échos, insistances : pénalité si même mot ou mot dérivé (les `longueur_racine_min` premières lettres en commun, élision ôtée : « l'amour »/« amour », « aimer »/« aimés ») : un mot qui rime avec lui-même est une reprise, pas une rime. Un mot grammatical et un mot lexical ne sont jamais le même mot (« dans »/« danse », « mais »/« maison », « la »/« là »). Dans un verbe suivi de pronoms, chaque syllabe se compare par la partie où elle s'écrit : « vous » rime avec lui-même dans « voulez-vous », et « aura-t-il » n'est pas le même mot que « fera-t-il » ; entre deux parties d'une même forme (« crois » et « moi » d'un seul « Crois-moi »), rime et écho ne comptent pas ; « peut-être », « là-bas », « lui-même » restent entiers |
| `penalite_compose` | 0.7 | rimes et échos : un mot et son composé (« raison »/« déraison », « armée »/« désarmée », « porte »/« apporte ») : l'effet est voulu, mais il tient à la racine autant qu'au son. Composé : un préfixe d'une liste (`Claudel::Racines::PREFIXES` : dé-, re-, en-, in-, sur-, entre-…), ou « a », « ra » et une consonne doublée, puis les `longueur_racine_min` premières lettres de l'autre mot ; le préfixe peut être suivi d'un trait d'union (« jour »/« demi-jour », « bois »/« sous-bois ») ; entre deux mots lexicaux seulement. La liste ne distingue pas un composé d'une rencontre (« vent »/« souvent », « main »/« demain »). Tout autre couple compte en entier (« raison »/« floraison », « jour »/« toujours ») ; 1.0 = pas de niveau intermédiaire |
| `niveaux_mots: { leger:, faible:, pas_fin_de_vers: }` | 0.7 / 0.2 / 0.7 | rimes et échos : ce que vaut un mot grammatical, qui se dit et fait écho, mais moins qu'un nom. `leger` : « pas » de la négation, « tout », « toute », « tous », « toutes » ; `faible` : les autres (« la », « dans », « qui »…). « pas », « rien », « tout », « or », « son », « vers » valent 1 quand ils sont noms ou pronoms (« ses pas », « tout est dit »), ce qu'une règle lit sur les mots voisins du vers. En fin de vers, toujours accentuée, tous valent 1 (« tout comme » rime avec « pomme »), sauf « pas » de la négation (`pas_fin_de_vers`) ; les inversions ne regardent pas la fin de vers. Une paire vaut le plus faible de ses deux mots ; un mot faible entre deux mots pleins ne défait pas leur écho |
| `ignorer_syllabes_fonctionnelles` | false | true : ces mots ne comptent pas du tout hors de la fin de vers, et `niveaux_mots` est sans effet (le calcul de claudel 1.3) |
| `poids_positions: { fin_de_vers:, cesure:, groupe: }` | 1.0 / 0.7 / 0.4 | poids des positions en vers classique (rimes) |
| `poids_positions_contemporain: { fin_de_vers:, groupe: }` | 1.0 / 0.7 | en vers contemporain : pas de césure, la fin de groupe en tient lieu |
| `phones_min` | 2 | rime et écho = voyelle et ce qui suit, ≥ 2 phones |
| `valeur_rime_pauvre` | 1.0 | rime pauvre (voyelle seule : « aimé »/« pensé », « ami »/« fini »), en fin de vers seulement, pas sur un e caduc ; `nil` ou 0 : ignorée |
| `facteur_e_dit` | 0.7 | rimes : même rime, mais le e caduc ne se dit que dans un des deux mots (« page » /pa.ʒə/ et « nuage » /nɥaʒ/) |
| `facteur_echo_e_dit` | 0.3 | rimes : mots pareils seulement avec le e dit (« passe » /pa.sə/ et « pas », « marche » /maʁ.ʃə/ et « pars ») ; `nil` ou 0 : ignorés |
| `plateau_rime`, `lambda_rime` | 3, 4.0 | rimes : poids plein jusqu'à 3 vers d'écart (abba, règle classique), puis `e^(−(Δv−3)/(λ·phones/2))` — une rime épaisse porte plus loin ; `lambda_rime: nil` = pas de décroissance |
| `bonus_vers`, `bonus_recurrence`, `pas_min` | 1.0, 1.0, 6 | poids du score de vers et de la récurrence de signature (motifs rythmiques) ; un vers de moins de `pas_min` syllabes ne compte qu'en partie (syllabes / `pas_min`), pour que des vers d'un mot ne fassent pas un rythme (`nil` ou 0 : en entier) |
| `poids_diction` | 0.3 | avec les accents de diction (`--diction`, `Scansion.avec_diction`) : part du rythme comptée sur les mesures fines, que coupent aussi les ˌ (le reste sur les mesures des groupes) ; un écho qu'un ˌ crée avec la mesure d'un autre groupe compte en entier. Provisoire. Sans accents de diction, sans effet |

Par exemple :

```ruby
Claudel.score(lines, mode: :contemporain, config: {
  poids_criteres: { rimes: 2.0, motifs_rythmiques: 0.5 }
})

Claudel.score(lines, mode: :contemporain, config: {
  proximite_lambda: 60.0,        # décroissance de la proximité (échos)
  penalite_mot: 0.05,            # pénalité même mot / mot dérivé (rimes, échos, insistances)
  poids_positions: { fin_de_vers: 1.0, cesure: 0.8, groupe: 0.6 } # rimes, vers classique
})
```

Les réglages sont vérifiés (`Claudel::Reglages`) : une clé inconnue (faute de
frappe, réglage d'une version passée) ou une valeur d'un autre genre que son
défaut lève `Claudel::ReglageInvalide` (une `ArgumentError`), dont le message
nomme le réglage et ce qui était attendu. Un nombre reste un nombre, `true` ou
`false` un booléen, un sous-réglage un `Hash` ; `nil` ne désactive que
`valeur_rime_pauvre`, `lambda_rime` et `pas_min` ; un poids de critère est
positif ou nul ; `calibration` est une `Claudel::Calibration`.

### Calibration sur un corpus

Les densités brutes des critères n'ont pas la même échelle ni la même
dispersion : sur le corpus contemporain de référence, les rimes tournent
autour de 0.036 (écart-type 0.020), les échos de 0.019 (0.009), les insistances de
0.097 (0.097) et le rythme de 0.091 (0.022). Sans calibration, un poids de 1.0
ne veut donc pas dire la même chose d'un critère à l'autre.

Une **calibration** retient, par critère, la moyenne et l'écart-type de la
densité sur un corpus ; chaque densité est alors centrée-réduite
(`z = (densité − moyenne) / écart-type`) avant pondération. Les poids ont
alors le même sens pour tous les critères (ce sont eux qui fixent la part de
chaque critère dans les écarts), et
le score se lit **en écarts-types** : 0 = poème moyen du corpus, +1 = un
écart-type plus dense. Sans calibration, rien ne change.

```sh
claudel --calibrer cal.json corpus/*.txt    # enregistre les statistiques
claudel --calibration cal.json poeme.txt     # score calibré
```

Le rapport ci-dessous est celui de la calibration de référence, faite avec
les accents de diction (`claudel --diction --calibration reference
dioptre4.txt`, voir plus bas) :

```
== dioptre4.txt (17 vers, 339 phones)
score de densité phonétique (calibré, en écarts-types) : +0.678  (plus dense que 90 % du corpus)
  rimes                    poids  0.5  brut    22.251  densité 0.06564  z +1.49  centile  93
  echos                    poids  1.0  brut    12.418  densité 0.03663  z +2.09  centile  97
  insistances              poids  0.5  brut    18.967  densité 0.05595  z -0.42  centile  37
  motifs_rythmiques        poids  1.0  brut    28.600  densité 0.08437  z -0.58  centile  27
```

```ruby
calibration = Claudel::Calibration.ajuster(corpus.map { |lines| Claudel.score(lines) })
calibration.sauvegarder('cal.json') # ... Claudel::Calibration.charger('cal.json')
Scansion.avec_diction { Claudel.score(lines, config: { calibration: Claudel::Calibration.reference }).score } # => +0.678
```

#### Calibrations d'exemple livrées

Le gem embarque trois calibrations dans `data/`, tirées d'un même fonds de
poèmes rangés par forme et par génération — leur
origine et la façon dont elles ont été faites sont décrites dans
[`data/README.md`](data/README.md) :

| Fichier | Corpus |
|---|---|
| `calibration.json` | **contemporaine**, la calibration de référence : vers libre d'auteurs nés depuis 1920 (diverses revues en ligne 2012–2026, recueils), 13 514 poèmes ou morceaux, 2 712 auteurs |
| `calibration_moderne.json` | **moderne** : vers libre d'auteurs nés de 1840 à 1919, 4 929 poèmes ou morceaux, 216 auteurs |
| `calibration_classique.json` | **classique** : vers mesuré du domaine public (XVIe–XXe s., théâtre compris ; corpus Malherbə, Wikisource), 43 607 poèmes ou morceaux, 562 auteurs |

Les z se lisent par rapport à la norme du corpus choisi : face à la poésie
contemporaine, un recueil rimé et mesuré ressort nettement positif sans que ce
soit une anomalie (*Les Châtiments* : +0.67) ; pour comparer des poèmes
classiques entre eux, prenez la calibration classique.

Depuis la 0.9.1, les trois sont faites avec les accents de diction de
scansion (`--diction`, ci-dessous) : un score à comparer avec elles se fait
avec eux aussi. Sans eux, la ligne de commande avertit que la calibration a
d'autres réglages ; les calibrations sans accents de diction sont celles de la
0.9.0.

```sh
claudel --diction --calibration reference poeme.txt   # = data/calibration.json (fichier local de ce nom : ./reference)
```
```ruby
Scansion.avec_diction { Claudel.score(lines, config: { calibration: Claudel::Calibration.reference }) }
```

**Centiles.** Une calibration retient aussi les centiles de chaque densité
(101 valeurs) et ceux du score aux poids par défaut. Le score se lit alors
aussi en rang : `result.criteres[:insistances][:centile]` (« plus dense que
85 % du corpus »), et `result.centile` pour le poème, si aucun poids n'a été
changé. C'est plus juste que le z pour un critère asymétrique : les
insistances ont en vers libre un écart-type égal à leur moyenne, et quelques
poèmes à 0 (environ 4 %). Les centiles ne servent qu'à la lecture ; le score combine
toujours des z. Une calibration d'avant claudel 0.6 n'a pas de centiles
(`centile` vaut alors nil) : refaites-la pour les avoir.

**Rythme et longueur des vers.** La densité du rythme suit la longueur des
vers : chaque vers n'est comparé qu'à lui-même (des mesures égales en son
sein), et un vers long a plus de mesures qui peuvent se répondre. Des poèmes
en vers de moins de 6 syllabes sortaient à −1 à −2,5 écarts-types sur le
rythme, ceux de 15 syllabes et plus à +1,3. Une calibration retient donc
aussi, pour le rythme, la pente de sa densité sur le logarithme de la
longueur médiane des vers du poème (`ajustement_longueur`), et le z du rythme
compare un poème à ce qu'on attend, dans le corpus, de vers de même
longueur (`result.longueur_vers` donne cette longueur). Il faut pour cela 30
poèmes au moins, de longueurs différentes ; sinon, et pour une calibration
d'avant claudel 1.0, le rythme se lit sans ajustement. Les rimes suivent
aussi la longueur des vers, en sens inverse, mais leur densité est réelle
(une rime revient plus souvent) : elles ne sont pas ajustées. Une
calibration de vers classique (la majorité de ses poèmes de régime
classique, comme `calibration_classique.json`) n'ajuste pas non plus le
rythme : la longueur du vers y est le mètre, et l'alexandrin garde le
rythme de ses mesures. Elle garde en revanche des normes par classe de
mètre (`classes`) : vers courts (odes, chansons, moins de 10 syllabes de
longueur médiane) et vers longs (décasyllabe et alexandrin). Un poème
classique se lit face à sa classe, sur les quatre critères : une ode face
aux odes, des alexandrins face aux alexandrins. Sans longueur de vers, ou
avec une calibration sans `classes`, il se lit face au corpus entier.

Les densités dépendent des réglages des critères (`proximite_lambda`…) : la
calibration enregistre ceux utilisés, et le CLI avertit si on l'applique avec
d'autres réglages (les poids, eux, peuvent changer librement). Une
calibration ne vaut que pour un corpus comparable à celui qui l'a produite.

## Outil de rapport (CLI)

Chaque fichier passé en argument est un poème (un vers par ligne, lignes
vides ignorées) ; le rapport affiche le score global et le détail par critère :

```sh
claudel --version | --help
claudel [--mode auto|classique|contemporain] [--registre soutenu|parle]
        [--nombres prudente|tous] [--diction]
        [--repetitions] [--moyenne] [--poids k=w,k=w] [--regler clé=valeur]...
        [--calibration cal.json|reference | --calibrer cal.json [--jobs N]]
        [--analyses DOSSIER] [--liste FICHIER]... <fichier...>
```

`--liste FICHIER` ajoute aux fichiers ceux que nomme FICHIER, un chemin par
ligne : pour un corpus trop grand pour une ligne de commande.
`--calibrer` répartit les poèmes sur tous les cœurs (`--jobs N` pour en
choisir le nombre, `--jobs 1` en série) ; le résultat est le même qu'en série.
Les rapports, eux, se font en série (`--jobs` sans `--calibrer` est signalé).
`--analyses DOSSIER` garde les analyses de scansion dans ce dossier et les y
relit, pour les rapports comme pour `--calibrer` : utile pour enchaîner
`script/normes_sons.rb --analyses DOSSIER` et plusieurs calculs sur les mêmes
poèmes. La clé est le texte, la façon de le lire (mode, registre, nombres,
accents de diction) et la version de scansion, pas son code : videz le dossier
après un changement non publié de scansion. Les analyses y sont gardées par
`Marshal`, qui peut exécuter du code en relisant : ne donnez à `--analyses`
qu'un dossier à vous.

`--registre parle` lit un poème contemporain au ton de la conversation : les e
caducs y tombent davantage (règle 1.2 c de scansion ; `soutenu` par défaut).
`--nombres tous` lit tous les nombres écrits en chiffres, pour un poème tapé
par son auteur. Sans l'option (ou `--nombres prudente`), scansion les lit
comme dans un texte récolté : restent muets un appel de note en fin de vers
(« les colombes 1 »), un entier de quatre chiffres ou plus (une année :
« 1852 »), le jour d'une date (« 3 janvier »), le 0 (souvent un « O » mal
lu) et une ligne qui n'a pas d'autres mots. L'option vaut aussi pour
`--calibrer`.
`--diction` lit le poème avec les accents de diction de scansion (règle 3.6,
à l'essai) : le rythme compte aussi les mesures que coupent les ˌ. Une
calibration faite avec `--calibrer --diction` le note dans ses réglages : elle
ne correspond qu'à des scores faits avec `--diction`, et inversement (les
calibrations livrées sont faites avec, depuis la 0.9.1).
`--poids rimes=2.0,motifs_rythmiques=0.5` règle les poids des
critères ; `--regler poids_positions.groupe=0.3` (notation pointée) règle n'importe
quel paramètre imbriqué — voir le tableau des réglages ci-dessus ;
`--regler lambda_rime=nil` désactive un réglage qui le permet. Un réglage
inconnu ou d'un autre genre que celui attendu est une erreur d'usage (code de
sortie 1), avant la lecture du premier fichier. `--moyenne`
affiche la moyenne des scores sur tous les fichiers donnés (comparaison de
corpus), sans les poèmes sans son, qui n'ont pas de score (« aucun » dans
leur rapport).

Un fichier illisible ou introuvable est signalé sur stderr sans interrompre
les fichiers suivants ; le code de sortie est alors 1. Un fichier de
calibration mal formé est refusé avant le premier poème, avec la raison.

`--repetitions` ajoute le détail de chaque répétition identifiée : pour une
insistance, le son, ses occurrences sur l'étendue (en syllabes), le vers
de sa fenêtre, sa surprise, son poids et sa part ; pour une syllabe ou une
inversion, les positions `v<vers>@<phone>`, mots, distance, proximité,
pénalité de mot et contribution — utile pour affiner les heuristiques :

Exemple (`claudel --mode contemporain dioptre4.txt`) :

```
== dioptre4.txt (17 vers, 339 phones)
score de densité phonétique : 0.05706
  rimes                    poids  0.5  brut    22.251  densité 0.06564
  echos                    poids  1.0  brut    12.418  densité 0.03663
  insistances              poids  0.5  brut    18.967  densité 0.05595
  motifs_rythmiques        poids  1.0  brut    25.000  densité 0.07375
```

```
$ claudel --moyenne mes_poemes/*.txt
...
== moyenne : 104 fichiers, score 0.06151 (médiane 0.05573, min 0.02858, max 0.28493)
```

```
$ claudel --repetitions --mode contemporain dioptre4.txt
== dioptre4.txt (17 vers, 339 phones)
score de densité phonétique : 0.05706
  ...
-- rimes et rimes internes : 12 formes, brut 22.251 --
  [rime ɛʁ] valeur 2, 7 occ., total 8.401
    v0 groupe -> v3 groupe : poids min 0.7, Δv=3 prox=1.000 mot×1.0 e×0.7, contrib=0.980
    v3 groupe -> v4 fin_de_vers : poids min 0.7, Δv=1 prox=1.000 mot×1.0, contrib=1.400
    ...
-- échos : 26 unités, brut 12.418 (top 26) --
  [inversee lɛst↔stɛl] valeur 4, 3 occ., total 2.396
    v1@29 "lestes" -> v7@161 "stèle" : valeur 4 d=132 prox=0.036 mot×1.0 contrib=0.145
    v7@161 "stèle" -> v8@180 "célestes" : valeur 4 d=19 prox=0.563 mot×1.0 contrib=2.251
    ...
-- insistances (assonances, allitérations) : 10 unités, brut 18.967 (top 10) --
  [insistance consonne v] ×3 sur 6 syll. (v15), surprise 3.40, poids 1.06, total 5.562 : suivie virevoltantes virevoltantes
  [insistance voyelle ɛ] ×5 sur 13 syll. (v4), surprise 3.53, poids 1.52, total 3.342 : chair faite sel pierre parallèle
  ...
-- motifs rythmiques : brut 25.000 ; signatures : [3, 4, 2] [4, 2, 4] [3, 4] ... --
  [vers régulier 2+2+2] v8, régularité 4, total 4.000
  [vers régulier 2+2+2+3] v13, régularité 4, total 4.000
  ...
-- apport par vers (densité) --
  v0    +0.0005  rim 0.76 éch 0.16 ins 0.00 ryt 0.00  étrangères à ton nom, miroir
  v1    +0.0027  rim 1.29 éch 0.57 ins 1.12 ryt 1.00  les alouettes lestes qui mélangent
  ...
```

## Les critères (état actuel)

| Critère | Id | Idée | Poids par défaut |
|---|---|---|---|
| Rimes et rimes internes | `:rimes` | échos **en position** : la voyelle de la syllabe et ce qui la suit, sans l'attaque (« âtre »/« grisâtres » : /atʁ/), avec la consonne d'appui d'une voyelle finale (« blés »/« mêlés » : /le/) et le w de « oi » (« soir »/« miroir » : /waʁ/, qui ne rime pas avec « regard »), ≥ 2 phones ; un e caduc prononcé n'y entre pas (« page » dit /pa.ʒə/ : /aʒ/), et la paire vaut ×0.7 si un seul des deux mots a le sien, ×0.3 si les deux mots ne sont pareils qu'avec lui (« passe »/« pas ») ; une paire vaut les phones communs à la fin des deux mots (léonine 4+ > riche 3 > suffisante 2) ; en fin de vers, une rime pauvre (voyelle seule : « aimé »/« pensé ») vaut 1 ; un mot qui rime avec lui-même ou un dérivé ×0.1, avec son composé ×0.7 (« raison »/« déraison ») ; fin de vers 1.0 ; en vers classique, césure 0.7 (6//6 de l'alexandrin, 4//4 de l'octosyllabe, 7//7 du vers de 14, si un groupe rythmique s'y arrête) et fins de groupe ˈ/ˌ 0.4 ; en vers contemporain, pas de césure et fins de groupe 0.7 ; rime portée par un mot grammatical affaiblie (`niveaux_mots` : ×0.7 ou ×0.2), sauf en fin de vers (« ou tout comme »/« la pomme », « or »/« mort ») ; poids plein jusqu'à 3 vers d'écart (plates, croisées, embrassées, sonnet, ballade), décroissance au-delà, plus lente pour une rime épaisse | 1.0 (contemporain : 0.5) |
| Échos de syllabes | `:echos` | les mêmes échos **hors position**, n'importe où dans le poème (une paire dont les deux syllabes sont en position est une rime, comptée par `:rimes`) ; et les **syllabes inversées**, consonnes échangées de part et d'autre de la voyelle, chaque groupe gardant son ordre (« mire » … « rime » : miʁ/ʁim ; « stèle » … « leste » : stɛl/lɛst, la syllabe gardant les consonnes de l'e caduc qui la suit), qui valent leur longueur comme un écho de même longueur ; k occurrences = k−1 paires, pondérées par la distance absolue en phones `proximité(d) = (d/(d+2))·e^(−d/40)` ; pénalité ×0.1 si même mot ou dérivé, ×0.7 pour un mot et son composé (« armée »/« désarmée ») ; syllabes de **mots grammaticaux** affaiblies (`niveaux_mots` : ×0.7 ou ×0.2 ; pas en fin de vers, sauf pour une inversion), e caducs (« alouet-tes ») ignorés | 0.5 (contemporain : 1.0) |
| Assonances et allitérations | `:insistances` | **insistances** (voir ci-dessous) : un son, voyelle ou consonne d'attaque, qui revient plus que prévu dans la fenêtre d'un vers ; un son isolé répété ne compte pas | 0.5 |
| Motifs rythmiques | `:motifs_rythmiques` | score de régularité `Rythme.score` par vers + récurrence de la signature dominante entre vers ; signature = tailles des mesures, d'un accent de groupe au suivant (`Rythme.signature_mesures`) ; un vers court (moins de 6 syllabes) ne compte qu'en partie | 1.0 |

### Insistances (assonance, allitération)

Une insistance est un son qui revient plus souvent que prévu dans un espace
court (et non chaque son répété dans tout le poème, qui mesurerait surtout
l'éventail des sons employés) :

- **positions** : la voyelle de chaque syllabe (assonance) et les consonnes
  de son attaque (allitération : /bl/ compte pour /b/ et pour /l/, « vesprée »
  a son /p/ ; pas la coda, qui rendait /l/ et /ʁ/ trop attendus), sauf les
  lettres isolées, épelées (« j j j / u u u » ; pas « a », « à », « y »,
  « ô »). Un e caduc (schwa hors début de mot : « alouet-tes ») ne donne que
  sa consonne, prononcée quoi qu'il en soit de l'e (les deux /t/ de
  « traîtres ») ; il ne compte ni pour les voyelles ni dans la longueur des
  fenêtres. Quand scansion fait tomber l'e, la consonne passe en coda et ne
  compte plus (« pourpre au » lu `puʁpʁ.o`) ;
- **fenêtre** : chaque vers, avec 3 syllabes de chaque côté, élargie à 20
  syllabes pour un vers court, prises sur autant de vers voisins qu'il faut
  (« senteurs » et « splendeur », à trois vers de 5 syllabes l'un de l'autre
  dans *L'Invitation au voyage*) ;
- **surprise** d'une suite de k occurrences sur n syllabes : `−log10 P(X ≥ k)`,
  X binomiale de probabilité p = fréquence du son dans une norme de corpus
  mixte (`data/normes_sons.json` : les corpus des calibrations, à poids
  égaux), et elle seule : un son qui revient dans tout le poème, sa
  signature, garde son crédit là où il se resserre. Deux suites entrelacées
  ne se diluent pas (« les alouettes lestes », /l/ et /t/ alternés) ; deux
  suites d'un même son dans des fenêtres voisines font une insistance ;
- **combinaison** : par fenêtre, la meilleure insistance de voyelle **plus** la
  meilleure insistance de consonne (l'effet de « Les sanglots longs / Des
  violons » tient aux deux ensemble), moins la surprise que donne le seul
  hasard dans une fenêtre de cette longueur (+ 0.5 écart-type), une fois ;
  chaque autre insistance de la fenêtre (une deuxième allitération) ajoute
  ce qui dépasse le hasard pour un son seul ;
- **poids** : +0.5 pour une syllabe accentuée, +0.5 pour un début de mot ;
  ×1.25 par partie de syllabe partagée avec une autre occurrence, comme une
  rime riche (« fleurs / senteurs » : la coda ; « odeurs / splendeur » :
  la coda et l'attaque) ; ×0.1 pour une occurrence d'un mot dérivé d'un mot
  déjà dans l'insistance (« pourpre … pourprée » ; deux syllabes d'un même
  mot ne sont pas une répétition). Un mot répété (au pluriel près) ne compte
  pas du tout dans sa fenêtre, ni comme occurrence ni comme essai : un mot
  qui revient n'est pas une allitération (« Sa maman son papa / ses mamans /
  ses papas… ») ; un mot grammatical peut revenir une fois (« qui … qui »),
  aucune dans une suite qui n'est faite que de mots grammaticaux (« sa son
  ses sans »). Les mots fonctionnels comptent (les /s/ de « ces » et « sur »
  chez Racine).

Racine (« Pour qui sont ces serpents… » : /s/ ×5), Verlaine (/l/ et /ɔ̃/) et
Ronsard (/p/ de « pourpre … point perdu … vesprée … plis … pourprée ») donnent
des insistances ; des phrases ordinaires, aucune ou presque (la norme est faite
de poèmes : une norme de prose ordinaire serait plus juste). Les familles de sons
(labiales, dentales…) ne sont pas encore prises en compte.

Chaque critère produit un score **brut**, normalisé en **densité**
(brut / nombre total de phones du poème), puis combiné :
`score = Σ poids·densité / Σ poids` — ou, avec une calibration, la même
moyenne pondérée des densités centrées-réduites : c'est elle qui fixe la part
de chaque famille d'échos, quelle que soit l'échelle de ses densités.

## Hors de portée

claudel lit des vers en mots séparés. Ce qui n'est pas fait ainsi, il ne
sait pas l'évaluer, et le dit plutôt que d'en donner un score sans valeur :

- **mots soudés** (« Dormirdanstonlit j'enrêvedepuisdesnuits ») : `Claudel.score`
  lève `Claudel::HorsDePortee` (une `ArgumentError`) quand au moins 3 mots
  ont 16 lettres ou plus et font au moins la moitié des mots du poème
  (`Claudel::Portee`). Le message dit pourquoi. `--calibrer` écarte ces
  poèmes sans échouer ; le rapport d'un fichier, lui, échoue.

La vérification ne lit que le texte : `Claudel.score(vers)` et le CLI la
font avant toute scansion. Qui analyse d'abord (`Claudel.analyser`, qui ne
vérifie rien) puis score les analyses peut appeler
`Claudel::Portee.verifier(vers)` en premier, pour ne pas scander un poème
qui sera refusé.

Restent hors de portée sans être détectés : un poème dans une autre langue
que le français, ou qui en contient beaucoup (espeak-ng sait lire d'autres
langues, mais les règles de scansion sont celles du français), et un poème
à typographie propre, comme un calligramme, dont le texte suit un dessin
plutôt que des vers. Aux corpus de calibration de les écarter.

## Architecture

```
lib/claudel.rb                              point d'entrée (require "claudel")
lib/claudel/phonemes.rb                     Claudel::Phonemes  — syllabes IPA -> phones
lib/claudel/unites.rb, inversions.rb        Claudel::Unites     — unités de répétition (Unite) ; les seules inversées
lib/claudel/racines.rb, chaines.rb          même mot, mot composé, autre mot ; saturation d'une chaîne d'échos
lib/claudel/parties_mots.rb                 le mot de chaque syllabe d'un verbe suivi de pronoms (« voulez-vous »)
lib/claudel/niveaux_mots.rb                 ce que vaut un mot grammatical dans les rimes et les échos
lib/claudel/mot_ou_nom.rb, mot_ou_nom/tout.rb  « pas », « tout », « or »… : nom ou mot grammatical
lib/claudel/positions.rb                    Claudel::Positions — positions remarquables d'un vers
lib/claudel/insistance.rb, insistance/*.rb  Claudel::Insistance — insistances, normes des sons
lib/claudel/rime.rb                         Claudel::Rime      — forme d'une rime ou d'un écho
lib/claudel/portee.rb                       Claudel::Portee    — poèmes hors de portée (HorsDePortee)
lib/claudel/criteres.rb                     Claudel::Criteres  — registre des critères
lib/claudel/reglages.rb                     Claudel::Reglages  — réglages connus, vérifiés (ReglageInvalide)
lib/claudel/criteres/rimes.rb, rimes_positions.rb, rimes_pauvres.rb, rimes_e_dit.rb  rimes et rimes internes ; leurs positions ; rimes pauvres de fin de vers ; e caduc prononcé
lib/claudel/criteres/echos.rb, echos_inversions.rb  échos de syllabes ; inversions
lib/claudel/criteres/insistances.rb         assonances et allitérations
lib/claudel/criteres/motifs_rythmiques.rb   motifs rythmiques
lib/claudel/calibration.rb, forme_calibration.rb  Claudel::Calibration — densités centrées-réduites ; forme d’un fichier lu
lib/claudel/ajustement_longueur.rb, classes_metre.rb  rythme rapporté à la longueur des vers ; normes par classe de mètre
lib/claudel/score.rb, par_vers.rb           Claudel.score -> ResultatScore (apport de chaque vers compris)
lib/claudel/parallele.rb, cache_analyses.rb  calcul d'un corpus sur plusieurs processus ; analyses gardées sur disque
lib/claudel/version.rb                      Claudel::VERSION
lib/claudel/cli.rb                          Claudel.lancer (via bin/claudel), mis en œuvre par Claudel::CLI
data/*.json                                 calibrations d'exemple (provenance : data/README.md)
script/split_corpus.rb                      découpe un corpus en unités pour --calibrer
script/normes_sons.rb                       normes des sons d'un ou plusieurs corpus (réglage normes)
```

L'API tient en peu de noms : `Claudel.analyser`, `Claudel.score` et
`Claudel.lancer` ; `Claudel::Calibration` (`ajuster`, `charger`, `reference`
et ses méthodes d'instance) ; `Claudel::Reglages` (`verifier`, `par_defaut`) ;
`Claudel::Portee.verifier` ; `Claudel::CacheAnalyses` ; `Claudel::Parallele`
(`map`, `coeurs`) ; `Claudel::Phonemes` ; `Claudel::Unites.mot_fonctionnel?` ;
le registre `Claudel::Criteres` (`tous`, `[]`, `enregistrer`,
`fusionner_reglages`) et le protocole d'un critère (`cle`, `poids_par_defaut`, `score_brut`, la constante
`DEFAUTS`, un Hash de ses réglages, vide s'il n'en a pas, et, facultatif,
`expliquer`) ; `Claudel::Insistance::Normes` (`comptes`,
`construire_depuis_comptes`, `reglages_de`) ; et les objets rendus (`ResultatScore`, `Repetition`, `Unite`,
`Criteres::Rimes::Repetition` et `OccurrencePosition`, `Criteres::Echos::Occurrence`,
`Criteres::MotifsRythmiques::Motif`, `Insistance::Cas`). Le reste est privé,
ou caché de la documentation générée quand il doit rester appelable d'un
module du gem à l'autre ; `spec/surface_spec.rb` en tient la liste.

Un poème est un `Array<Scansion::Accents::Analyse>` (voir
`Claudel.analyser`). Les unités de répétition portent leur position **absolue
en phones** dans le poème et le mot d'origine. Un phone vaut 1 phone même sur
plusieurs codepoints (voyelles nasales : la marque combinante est rattachée au
caractère de base) ; une affriquée en vaut deux (« tch » : /t/ et /ʃ/).

## Licence

Copyright (C) 2026 anantone.

claudel est un logiciel libre, sous licence GNU Affero General Public License,
version 3 ou toute version ultérieure : voir [LICENSE](LICENSE). Il est
distribué sans aucune garantie. Les versions jusqu'à 0.8.0 ont été publiées
sous licence MIT.

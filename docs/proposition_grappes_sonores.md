# Grappes sonores — assonance et allitération locales

Conception des grappes sonores du critère 1 (`lib/claudel/grappes.rb`),
implémentées le 2026-11-28. Le résumé utilisateur est dans le README
(« Grappes sonores »).

## 1. Le problème

Compter chaque phone répété dans tout le poème (k occurrences = k−1 paires,
pondérées par la distance) additionnait l'éventail des sons du poème plutôt
que des effets ponctuels : avec 30 à 40 phones en français, toute paire d'un
son fréquent (/a/, /e/, /l/, /ʁ/) est proche. Sur les échantillons, un
poème aux sons mélangés au hasard obtenait presque le même score (R² 0.82) :
le calcul mesurait **quels sons** le poème emploie, pas **où** il les
rapproche.

## 2. Ce que disent les sources

- **Définitions** (Wikipédia, d'après Mazaleyrat et Molinié, *Vocabulaire de
  la stylistique*) : l'allitération répète une consonne, « souvent à
  l'attaque des syllabes accentuées », dans un même vers ou une même phrase ;
  l'effet est d'autant plus perceptible que les mots sont proches. Les
  groupes de consonnes (bl, tr) ne comptent pas comme unité, sauf gn.
  L'assonance répète une voyelle (orale ou nasale), fréquemment en position
  accentuée. Aucune source ne fixe de nombre minimal d'occurrences ni de
  distance chiffrée.
- **Assonance métrique** (De Grève) : homophonie de la seule voyelle tonique
  en fin de vers (« chaste »/« frappe »). C'est déjà le domaine du critère 2
  (positionnel) ; ce critère-ci ne vise que l'assonance « harmonique »,
  dans le corps du vers.
- **Fréquence de fond** : Delbouille (*Poésie et sonorités*, 1961) a
  critiqué la tradition de Grammont (*Le vers français*, 1913), qui prêtait
  un sens aux sons. Pour lui, l'effet d'une sonorité dépend de son contexte.
  Je n'ai pas pu lire le livre, donc rien de chiffré ne lui est attribué ici.
- **Fréquence ou distribution** : Smolinsky (ICPhS 2003) compare des poèmes à
  un témoin en prose, et note qu'une fréquence d'apparence normale peut
  cacher une distribution anormale, un son groupé à un seul endroit. C'est
  exactement la distinction demandée.
- **Calcul** : Kao & Jurafsky (Stanford, 2012/2015) comptent une allitération
  quand deux mots consécutifs ont la même consonne initiale. Une thèse
  compare la fréquence de ces procédés à un taux de base tiré de phrases
  ordinaires (corpus Brown). Un état de l'art de 2024 note qu'il n'existe pas
  de jeu de données annoté pour l'allitération : nos propres exemples
  serviront de témoins.

Retenu pour la proposition :
1. Une **position** : le noyau vocalique pour l'assonance, l'attaque
   consonantique pour l'allitération (l'accent et l'initiale du mot comme
   variantes).
2. Une **fenêtre courte**, de l'ordre du vers.
3. Une **fréquence attendue** : la norme de la langue, et, pour un poème
   assez long, la sienne propre.

## 3. Le modèle retenu

| Point | Choix |
|---|---|
| Positions | une par syllabe : la voyelle (assonance) et la première consonne de l'attaque (allitération : /bl/ compte comme /b/) ; pas les e caducs (schwa hors début de mot), pour que les grappes ne dépendent pas des décisions d'e caduc |
| Fenêtre | le vers, avec les 3 dernières syllabes du précédent et les 3 premières du suivant, élargie à 16 syllabes pour un vers court |
| Fréquence attendue | `p = (n_son + α·p_corpus) / (n_positions + α)`, α = 60 ; `p_corpus` : corpus mixte (échantillons, *Châtiments*, Racine, à poids égaux, `data/normes_sons.json`) |
| Surprise | `−log10 P(X ≥ k)`, X binomiale sur l'étendue de la grappe |
| Combinaison | par fenêtre, la meilleure grappe de voyelle **plus** la meilleure de consonne, moins la surprise du seul hasard pour cette longueur (loi nulle, + 0.5 écart-type) |
| Poids | +0.5 syllabe accentuée, +0.5 début de mot ; ×0.1 pour une occurrence qui répète un mot de la grappe, sauf un mot grammatical |
| Mots fonctionnels | inclus : les /s/ de « ces » et « sur » portent l'allitération de Racine |
| Intégration | dans le critère 1, dont les grappes remplacent les phones (poids 0) ; 4.0 par point de surprise |

**Pourquoi combiner voyelle et consonne.** Comptées séparément, chacune
contre sa propre loi nulle, Verlaine ne passe presque pas (0.14) et des
phrases ordinaires prennent des points ; combinées, Verlaine passe (0.78) et
les phrases témoins restent à 0.

**Pourquoi une loi nulle par longueur.** Dans 12 syllabes, le hasard seul
donne déjà 2.8 ± 1.9 points de surprise : additionner toutes les grappes
d'une fenêtre faisait passer des phrases ordinaires devant Verlaine. La loi
nulle (400 fenêtres tirées selon les normes, de 3 à 40 syllabes) est rangée
dans `data/normes_sons.json`.

**Pourquoi α = 60.** Un poème court est jugé contre la langue, un poème long
surtout contre lui-même ; avec α = 200, le score suivait davantage
l'inventaire (R² 0.72 sur les *Châtiments*), avec 60, R² ≤ 0.27 sur les
trois corpus.

**Mots répétés.** Le retour de « qui … qui » chez Racine fait partie du son
du vers et garde tout son poids (`penalite_mot_fonctionnel: true` rétablit la
pénalité).

## 4. Résultats

- Racine, « Pour qui sont ces serpents… » : /s/ ×5 ; Verlaine, « Les
  sanglots longs… » : /l/ ×4 et /o/ ×3 ; dioptre4 : /l/ ×8 (« les
  alouettes lestes mélangent l'œil l'ombre le soleil », sur deux fenêtres
  fondues) ; phrases témoins : rien.
- Part des écarts du critère 1 entre échantillons retrouvée quand on
  mélange les syllabes de chaque poème : R² 0.14 (contre 0.69 avec les
  phones).

## 5. Reste à faire

- Familles de sons (labiales, dentales…, ou traits comme chez Smolinsky), à
  un second niveau à poids réduit.
- Un affichage dédié dans Atelier (onglet « Sons ») : les grappes y
  apparaissent pour l'instant comme répétitions de voyelle ou de consonne.

## Sources

- Wikipédia, [Allitération](https://fr.wikipedia.org/wiki/Allit%C3%A9ration) et
  [Assonance](https://fr.wikipedia.org/wiki/Assonance) (Mazaleyrat et Molinié ; De Grève).
- S. Smolinsky, [« The hidden sound-structures of poetry »](https://www.internationalphoneticassociation.org/icphs-proceedings/ICPhS2003/papers/p15_2757.pdf), ICPhS 2003.
- J. Kao et D. Jurafsky, [« A Computational Analyse of Style, Affect, and Imagery in Contemporary Poetry »](https://aclanthology.org/W12-2502.pdf) (2012) ; [version LiLT 2015](https://nlp.stanford.edu/pubs/lilt15.pdf).
- [Computational Approaches to the Detection of Lesser-Known Rhetorical Figures](https://arxiv.org/pdf/2406.16674) (état de l'art, 2024).
- P. Delbouille, *Poésie et sonorités*, Les Belles Lettres, 1961 (non consulté) ; [notice ULiège (éd. 1984)](https://donum.uliege.be/handle/2268.1/12533).
- M. Grammont, *Le vers français* (1913), [texte sur archive.org](https://www.archive.org/download/leversfranai00gram/leversfranai00gram.pdf) ; A. Chevrier, [« Vers isoverbal et poésie allitérative chez Queneau »](https://shs.cairn.info/article/POETI_163_0309/pdf?lang=fr&download=1&ID_ARTICLE=POETI_163_0309), *Poétique* 163.

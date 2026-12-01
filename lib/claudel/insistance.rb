# frozen_string_literal: true

require 'json'
require_relative 'phonemes'
require_relative 'unites'

#
# insistance.rb — assonance et allitération mesurées comme des INSISTANCES LOCALES
# (choix arrêtés le 2026-11-28 ; proposition et mesures dans les notes de
# conception, hors du gem : poems/ruby/lab/proposition_grappes_sonores.md).
#
# Le critère 1 comptait chaque phone répété dans tout le poème : il mesurait
# l'éventail des sons employés (82 % des écarts entre poèmes venaient de
# l'inventaire seul) plutôt que l'effet ponctuel d'un son rapproché.
# Une insistance est un son qui revient plus souvent que prévu dans un espace
# court :
#
# 1. POSITIONS, une par syllabe, lues dans scansion (Analyse#sons) : la
#    voyelle noyau (assonance) et la première consonne de l'attaque
#    (allitération : /bl/ compte comme /b/). Un e caduc (Son#e_caduc :
#    « alouet-tes les-tes ») n'est pas une position : les insistances ne
#    dépendent pas des décisions d'e caduc. « le », « de », « re- » oui.
# 2. FENÊTRE : chaque vers, avec la fin du précédent et le début du suivant
#    (+debord+ syllabes de chaque côté), élargie à +fenetre_min+ syllabes pour
#    les vers courts. Ces fenêtres se recouvrent quand les vers sont courts :
#    l'excédent d'une fenêtre est multiplié par min(1, syllabes du vers /
#    +pas_min+), si bien que le score suit la longueur du texte, pas sa coupe
#    en vers.
# 3. SURPRISE d'une suite de k occurrences d'un son sur une étendue de n
#    syllabes : −log10 P(X >= k), X ~ Binomiale(n, p), où p est la fréquence
#    du son à cette position dans la norme du corpus (mixte), rapprochée de
#    sa fréquence dans le poème : p = (compte + α·p_norme) / (syllabes + α).
#    Dans chaque fenêtre, pour chaque son présent 3 fois au moins, la
#    meilleure suite (au moins +t_min+) ; un même son ne compte qu'une fois
#    (les insistances retenues ne se chevauchent pas) : deux suites d'un même son
#    qui se chevauchent d'une fenêtre à la voisine se fondent si la réunion
#    est au moins aussi surprenante (Insistance::Selection), et la loi nulle
#    prend alors la longueur de l'insistance fondue.
# 4. COMBINAISON : par fenêtre, la meilleure insistance de voyelle PLUS la
#    meilleure insistance de consonne — l'effet de « Les sanglots longs / Des
#    violons » tient aux deux ensemble. Le hasard seul produit déjà une
#    certaine surprise, qui croît avec la longueur de la fenêtre : on
#    retranche la moyenne de cette surprise sur des fenêtres tirées au hasard
#    selon la norme, plus +z0+ écarts-types (loi nulle, voir Normes).
#    L'excédent est réparti entre les deux insistances au prorata de leur poids.
# 5. POIDS : une occurrence vaut 1 + +poids_accent+ si sa syllabe porte un
#    accent (ˈ ou ˌ), + +poids_initiale+ si elle ouvre un mot ; une
#    occurrence dont le mot répète (ou dérive d') un mot déjà dans l'insistance
#    vaut ×+penalite_mot+, sauf un mot grammatical (« qui … qui » garde
#    tout son poids ; +penalite_mot_fonctionnel+ rétablit la pénalité). Le poids d'une insistance est la moyenne de ses
#    occurrences, rapportée au poids moyen d'une syllabe du poème.
# Les mots fonctionnels comptent (les /s/ de « ces » et « sur » portent
# l'allitération de Racine). Familles de sons (labiales, dentales…) : pas
# encore, voir la proposition.
#
# Fichiers : insistances/statistiques.rb (surprise binomiale, meilleure suite),
# insistances/normes.rb (normes du corpus, loi nulle), insistances/analyse.rb (un
# poème).
#
module Claudel
  # Insistances d'un poème (voir l'en-tête).
  module Insistance
    # Une insistance : son (+forme+) à une position (+emplacement+ = :voyelle ou
    # :consonne), ses occurrences (Claudel::Unite, type :phone), +etendue+ en
    # syllabes, +surprise+ (−log10 p), +poids+ (poids relatif des
    # occurrences), +fenetre+ (indice du vers de la fenêtre), +total+ (part
    # de l'excédent de la fenêtre).
    Cas = Struct.new(:emplacement, :forme, :occurrences, :etendue, :surprise, :poids, :fenetre, :total,
                     keyword_init: true)

    # Position d'une syllabe : son de la voyelle (+v+) et de l'attaque (+c+),
    # leur indice absolu en phones, accent, début de mot, mot.
    Emplacement = Struct.new(:vers, :v, :c, :debut_v, :debut_c, :accent, :initiale, :mot, keyword_init: true)

    # Position -> champ de Emplacement portant le son.
    EMPLACEMENTS = { voyelle: :v, consonne: :c }.freeze

    class << self
      # Insistances retenues (total > 0), par total décroissant.
      # @param poem [Array<Scansion::Accents::Analyse>]
      # @param cfg [Hash] réglages (voir Criteres::Insistances::DEFAUTS[:insistances])
      # @param facteur_mot [#call] (mot1, mot2) -> 1.0 ou pénalité de mot
      # @return [Array<Cas>]
      def du_poeme(poem, cfg, facteur_mot)
        Analyse.new(emplacements(poem), cfg, facteur_mot).insistances
      end

      # Une position par syllabe (voir Emplacement), sauf les e caducs.
      # @return [Array<Emplacement>]
      def emplacements(poem)
        offset = 0
        poem.each_with_index.flat_map do |analysis, verse|
          emplacements_vers(analysis, verse, offset).tap { offset += Phonemes.de_syllabes(analysis.syllabes).size }
        end
      end

      # Normes du corpus (voir Normes.load).
      def normes(cfg) = Normes.charger(cfg)

      private

      def emplacements_vers(analysis, verse, offset)
        accented = syllabes_accentuees(analysis)
        words = Unites.table_mots(analysis)
        analysis.sons.each_with_index.filter_map do |son, i|
          start = offset
          offset += son.phones.size
          next if son.e_caduc

          emplacement_de(son, start, vers: verse, accent: accented.include?(i), initiale: son.initiale, mot: words[i])
        end
      end

      # Syllabes accentuées (accent de groupe ˈ ou de mot ˌ).
      def syllabes_accentuees(analysis) = analysis.accents | analysis.accents_mots.to_a

      def emplacement_de(son, offset, **attrs)
        Emplacement.new(v: son.voyelle, debut_v: son.voyelle && (offset + son.phones.index(son.voyelle)),
                        c: son.attaque, debut_c: offset, **attrs)
      end
    end
  end
end

require_relative 'insistance/statistiques'
require_relative 'insistance/normes'
require_relative 'insistance/selection'
require_relative 'insistance/analyse'

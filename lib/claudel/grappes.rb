# frozen_string_literal: true

require 'json'
require_relative 'phonemes'
require_relative 'unites'

#
# grappes.rb — assonance et allitération mesurées comme des GRAPPES LOCALES
# (docs/proposition_grappes_sonores.md, choix arrêtés le 2026-11-28).
#
# Le critère 1 comptait chaque phone répété dans tout le poème : il mesurait
# l'éventail des sons employés (82 % des écarts entre poèmes venaient de
# l'inventaire seul) plutôt que l'effet ponctuel d'un son rapproché.
# Une grappe est un son qui revient plus souvent que prévu dans un espace
# court :
#
# 1. POSITIONS, une par syllabe : la voyelle noyau (assonance) et la première
#    consonne de l'attaque (allitération : /bl/ compte comme /b/). Une
#    syllabe en schwa qui n'ouvre pas son mot (e caduc compté : « alouet-tes
#    les-tes ») n'est pas une position : les grappes ne dépendent pas des
#    décisions d'e caduc. « le », « de », « re- » restent des positions.
# 2. FENÊTRE : chaque vers, avec la fin du précédent et le début du suivant
#    (+spill+ syllabes de chaque côté), élargie à +window_min+ syllabes pour
#    les vers courts.
# 3. SURPRISE d'une suite de k occurrences d'un son sur une étendue de n
#    syllabes : −log10 P(X >= k), X ~ Binomiale(n, p), où p est la fréquence
#    du son à cette position dans la norme du corpus (mixte), rapprochée de
#    sa fréquence dans le poème : p = (compte + α·p_norme) / (syllabes + α).
#    Dans chaque fenêtre, pour chaque son présent 3 fois au moins, la
#    meilleure suite (au moins +t_min+) ; un même son ne compte qu'une fois
#    (les grappes retenues ne se chevauchent pas).
# 4. COMBINAISON : par fenêtre, la meilleure grappe de voyelle PLUS la
#    meilleure grappe de consonne — l'effet de « Les sanglots longs / Des
#    violons » tient aux deux ensemble. Le hasard seul produit déjà une
#    certaine surprise, qui croît avec la longueur de la fenêtre : on
#    retranche la moyenne de cette surprise sur des fenêtres tirées au hasard
#    selon la norme, plus +z0+ écarts-types (loi nulle, voir Normes).
#    L'excédent est réparti entre les deux grappes au prorata de leur poids.
# 5. POIDS : une occurrence vaut 1 + +stress_weight+ si sa syllabe porte un
#    accent (ˈ ou ˌ), + +initial_weight+ si elle ouvre un mot ; une
#    occurrence dont le mot répète (ou dérive d') un mot déjà dans la grappe
#    vaut ×+word_penalty+, sauf un mot grammatical (« qui … qui » garde
#    tout son poids ; +function_word_penalty+ rétablit la pénalité). Le poids d'une grappe est la moyenne de ses
#    occurrences, rapportée au poids moyen d'une syllabe du poème.
# Les mots fonctionnels comptent (les /s/ de « ces » et « sur » portent
# l'allitération de Racine). Familles de sons (labiales, dentales…) : pas
# encore, voir la proposition.
#
# Fichiers : grappes/statistiques.rb (surprise binomiale, meilleure suite),
# grappes/normes.rb (normes du corpus, loi nulle), grappes/analyse.rb (un
# poème).
#
module Claudel
  # Grappes sonores d'un poème (voir l'en-tête).
  module Grappes
    # Une grappe : son (+form+) à une position (+slot+ = :voyelle ou
    # :consonne), ses occurrences (Claudel::Unit, type :phone), +span+ en
    # syllabes, +surprise+ (−log10 p), +weight+ (poids relatif des
    # occurrences), +window+ (indice du vers de la fenêtre), +total+ (part
    # de l'excédent de la fenêtre).
    Grappe = Struct.new(:slot, :form, :occurrences, :span, :surprise, :weight, :window, :total,
                        keyword_init: true)

    # Position d'une syllabe : son de la voyelle (+v+) et de l'attaque (+c+),
    # leur indice absolu en phones, accent, début de mot, mot.
    Slot = Struct.new(:verse, :v, :c, :v_start, :c_start, :stress, :initial, :word, keyword_init: true)

    # Position -> champ de Slot portant le son.
    SLOTS = { voyelle: :v, consonne: :c }.freeze

    class << self
      # Grappes retenues (total > 0), par total décroissant.
      # @param poem [Array<Scansion::Accents::Analysis>]
      # @param cfg [Hash] réglages (voir RepetitionGenerale::DEFAULTS[:grappes])
      # @param word_factor [#call] (mot1, mot2) -> 1.0 ou pénalité de mot
      # @return [Array<Grappe>]
      def of(poem, cfg, word_factor)
        Analyse.new(slots(poem), cfg, word_factor).grappes
      end

      # Une position par syllabe (voir Slot), sauf les e caducs (schwa hors
      # début de mot).
      # @return [Array<Slot>]
      def slots(poem)
        offset = 0
        poem.each_with_index.flat_map do |analysis, verse|
          verse_slots(analysis, verse, offset).tap { offset += Phonemes.of_syllables(analysis.syllables).size }
                                              .reject { |s| e_caduc?(s) }
        end
      end

      # Normes du corpus (voir Normes.load).
      def norms(cfg) = Normes.load(cfg)

      private

      def verse_slots(analysis, verse, offset)
        accented = stressed(analysis)
        words = Units.word_map(analysis)
        analysis.syllables.each_with_index.map do |syl, i|
          phones = Phonemes.of_syllable(syl)
          attrs = { verse: verse, stress: accented.include?(i), initial: word_start?(words, i), word: words[i] }
          slot_of(phones, offset, **attrs).tap { offset += phones.size }
        end
      end

      def word_start?(words, idx) = idx.zero? || words[idx] != words[idx - 1]

      def e_caduc?(slot) = slot.v == 'ə' && !slot.initial

      # Syllabes accentuées (accent de groupe ˈ ou de mot ˌ).
      def stressed(analysis) = analysis.accents | analysis.word_accents.to_a

      def slot_of(phones, offset, **attrs)
        nucleus = phones.index { |ph| Phonemes.vowel?(ph) }
        Slot.new(v: nucleus && phones[nucleus], v_start: nucleus && (offset + nucleus),
                 c: nucleus&.positive? ? phones[0] : nil, c_start: offset, **attrs)
      end
    end
  end
end

require_relative 'grappes/statistiques'
require_relative 'grappes/normes'
require_relative 'grappes/analyse'

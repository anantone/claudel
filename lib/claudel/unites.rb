# frozen_string_literal: true

require_relative 'phonemes'

#
# unites.rb — unités de répétition phonétique (notes §1) extraites d'un poème.
#
# Un poème = Array<Scansion::Accents::Analysis> (voir Claudel.analyze).
# Chaque occurrence d'unité porte sa position ABSOLUE en phones dans le
# poème — indépendamment des frontières de vers (notes §2) — et le mot
# (surface du token scansion) dont elle provient, pour la pénalité de
# répétition de mot/dérivé (notes §2).
#
# Types d'unité :
#   :phone    — un phone (allitération / assonance) ;
#   :syllabe  — une syllabe entière ;
#   :inversee — une syllabe lue dans l'un ou l'autre sens (>= 2 phones, non
#               palindrome) : « ʃɛʁ » et « ʁɛʃ » partagent la forme
#               « ʁɛʃ↔ʃɛʁ » (clé commune aux deux sens, ordre canonique) ;
#               +reading+ dit dans quel sens se lit l'occurrence. Une
#               inversion n'est comptée qu'entre occurrences de sens
#               DIFFÉRENTS (côté critère) : deux « sœʁ » identiques sont une
#               répétition de syllabe, pas une inversion. La valeur croît
#               avec la longueur (pondération côté critère — notes §1c).
# Un e caduc (syllabe en schwa qui n'ouvre pas son mot : « alouet-tes »)
# ne donne ni :syllabe ni :inversee — sa présence dépend des décisions d'e
# caduc de scansion, pas d'un effet sonore ; « le », « de », « re- » oui.
#

module Claudel
  # Occurrence d'une unité de répétition dans un poème.
  # - +type+  : :phone | :syllabe | :inversee
  # - +form+  : forme comparée (le phone, la syllabe, ou la syllabe renversée)
  # - +verse+ : index du vers dans le poème
  # - +start+, +stop+ : indices ABSOLUS (en phones) du premier/dernier phone
  # - +word+  : surface du token (mot) contenant l'occurrence (nil si ponctuation)
  # - +reading+ : pour :inversee, la syllabe telle qu'elle se lit à cet
  #   endroit (l'un des deux sens de +form+) ; nil pour les autres types
  Unit = Struct.new(:type, :form, :verse, :start, :stop, :word, :reading, keyword_init: true)

  # Extraction des unités de répétition d'un poème (voir en-tête).
  module Units
    module_function

    # Sépare les deux sens d'une forme :inversee (« ʁɛʃ↔ʃɛʁ »).
    SEPARATEUR_INVERSION = '↔'

    # Extrait toutes les occurrences d'unités d'un poème.
    # @param poem [Array<Scansion::Accents::Analysis>]
    # @return [Array<Unit>]
    def extract(poem)
      units = []
      offset = 0 # index absolu (en phones) du début du vers courant
      poem.each_with_index do |analysis, verse_idx|
        units.concat(extract_verse(analysis, verse_idx, offset))
        offset += Phonemes.of_syllables(analysis.syllables).size
      end
      units
    end

    # Index des occurrences par unité : { [type, forme] => [Unit, ...] }.
    # C'est la matière du critère 1 (répétitions) et du critère 2 (positions).
    # @param poem [Array<Scansion::Accents::Analysis>]
    # @return [Hash{Array => Array<Unit>}]
    def occurrences(poem)
      extract(poem).group_by { |u| [u.type, u.form] }
    end

    # Extrait les unités d'un seul vers.
    # @param analysis [Scansion::Accents::Analysis]
    # @param verse_idx [Integer] index du vers dans le poème
    # @param offset [Integer] index absolu (en phones) du début du vers
    # @return [Array<Unit>]
    def extract_verse(analysis, verse_idx, offset)
      word_of = word_map(analysis)
      units = []
      pos = offset
      analysis.syllables.each_with_index do |syl, syl_idx|
        phones = Phonemes.of_syllable(syl)
        found = syllable_units(syl, phones, verse_idx, pos, word_of[syl_idx])
        units.concat(e_caduc?(phones, word_of, syl_idx) ? found.select { |u| u.type == :phone } : found)
        pos += phones.size
      end
      units
    end

    # Unités portées par une syllabe : chacun de ses phones, la syllabe
    # elle-même, et son inversée (seulement si >= 2 phones et non
    # palindrome — notes §1c).
    # @return [Array<Unit>]
    def syllable_units(syl, phones, verse_idx, start, word)
      stop = start + phones.size - 1
      units = phones.each_with_index.map do |phone, k|
        Unit.new(type: :phone, form: phone, verse: verse_idx, start: start + k, stop: start + k, word: word)
      end
      units << Unit.new(type: :syllabe, form: syl, verse: verse_idx, start: start, stop: stop, word: word)
      inversion = inversion_unit(phones, verse_idx, start, word)
      units << inversion if inversion
      units
    end

    # Syllabe en schwa qui n'ouvre pas son mot (« alouet-tes », « les-tes »).
    def e_caduc?(phones, word_of, syl_idx)
      phones.include?('ə') && syl_idx.positive? && word_of[syl_idx] == word_of[syl_idx - 1]
    end

    # Unité :inversee d'une syllabe, ou nil si elle a moins de 2 phones ou
    # se lit pareil dans les deux sens (palindrome).
    # @return [Unit, nil]
    def inversion_unit(phones, verse_idx, start, word)
      return nil if phones.size < 2 || phones.reverse == phones

      Unit.new(type: :inversee, form: inversion_form(phones), verse: verse_idx, start: start,
               stop: start + phones.size - 1, word: word, reading: phones.join)
    end

    # Forme commune aux deux sens d'une syllabe : « ʃɛʁ » et « ʁɛʃ » ->
    # « ʁɛʃ↔ʃɛʁ » (les deux lectures triées, jointes par SEPARATEUR_INVERSION).
    # @param phones [Array<String>]
    # @return [String]
    def inversion_form(phones)
      [phones.join, phones.reverse.join].sort.join(SEPARATEUR_INVERSION)
    end

    # Les deux sens d'une forme :inversee.
    # @return [Array<String>]
    def inversion_readings(form)
      form.split(SEPARATEUR_INVERSION)
    end

    # Correspondance indice de syllabe -> surface du mot (token scansion).
    # @param analysis [Scansion::Accents::Analysis]
    # @return [Hash{Integer => String}]
    def word_map(analysis)
      map = {}
      analysis.tokens.each do |t|
        next unless t.debut && t.fin

        (t.debut..t.fin).each { |syl_idx| map[syl_idx] = t.surface }
      end
      map
    end

    # @return [Boolean] même mot, ou préfixe commun >= +root_min+ (après
    # normalisation : casse et diacritiques ignorées, « aimer »/« aimés »)
    # — pénalité de mot du critère 1 (répétitions et grappes).
    def same_or_derived?(word1, word2, root_min)
      return false if word1.nil? || word2.nil?

      norm1 = normalize_word(word1)
      norm2 = normalize_word(word2)
      norm1 == norm2 || common_prefix_length(norm1, norm2) >= root_min
    end

    # Normalise une surface de mot pour la comparaison (minuscules, sans accents).
    def normalize_word(word)
      word.unicode_normalize(:nfd).gsub(/\p{Mn}/, '').downcase
    end

    # Longueur du préfixe commun de deux chaînes.
    def common_prefix_length(first, second)
      n = [first.size, second.size].min
      i = 0
      i += 1 while i < n && first[i] == second[i]
      i
    end

    # Fragments clitiques (miroir de la liste privée de scansion) : en français,
    # une partie d'une lettre ne peut être qu'un clitique (l', n', d'…).
    FRAGMENTS_CLITIQUES = %w[c d j l m n s t].freeze

    # @return [Boolean] mot fonctionnel : toutes ses parties sont dans
    # Scansion::Accents::MOTS_FONCTIONNELS ou un fragment clitique
    # (« n'est » oui, « l'ombre » non, « qu'amer » non).
    def function_word?(word)
      return false if word.nil?

      parts = word.downcase.split(/['’-]/).reject(&:empty?)
      !parts.empty? && parts.all? do |part|
        FRAGMENTS_CLITIQUES.include?(part) || Scansion::Accents::MOTS_FONCTIONNELS.key?(part)
      end
    end
  end
end

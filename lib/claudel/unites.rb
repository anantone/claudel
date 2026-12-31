# frozen_string_literal: true

require_relative 'phonemes'
require_relative 'parties_mots'

#
# unites.rb — unités de répétition phonétique (notes §1) extraites d'un poème.
#
# Un poème = Array<Scansion::Accents::Analyse> (voir Claudel.analyser).
# Chaque occurrence d'unité porte sa position ABSOLUE en phones dans le
# poème — indépendamment des frontières de vers (notes §2) — et le mot
# (surface du token scansion) dont elle provient, pour la pénalité de
# répétition de mot/dérivé (notes §2).
#
# Types d'unité :
#   :phone    — un phone (allitération / assonance) ;
#   :syllabe  — une syllabe entière ;
#   :inversee — une syllabe dont on échange les consonnes de part et
#               d'autre de la voyelle, chaque groupe gardant son ordre :
#               « ʃɛʁ » ↔ « ʁɛʃ » (chair … rêche), « stɛl » ↔ « lɛst »
#               (stèle … leste). Les deux lectures partagent la forme
#               « ʁɛʃ↔ʃɛʁ » (clé commune, ordre canonique) ; +lecture+ dit
#               dans quel sens se lit l'occurrence. Une syllabe suivie d'un
#               e caduc donne aussi la lecture où elle garde les consonnes
#               de celui-ci, telle qu'on la dit sans lui (« les-tes » : lɛs
#               et lɛst ; « stè-le » : stɛ et stɛl). Une
#               inversion n'est comptée qu'entre occurrences de sens
#               DIFFÉRENTS (côté critère) : deux « sœʁ » identiques sont une
#               répétition de syllabe, pas une inversion. La valeur croît
#               avec la longueur (pondération côté critère — notes §1c).
# Un e caduc (Scansion::Accents::Son#e_caduc : « alouet-tes ») ne donne ni
# :syllabe ni :inversee — sa présence dépend des décisions d'e
# caduc de scansion, pas d'un effet sonore ; « le », « de », « re- » oui.
#

module Claudel
  # Occurrence d'une unité de répétition dans un poème.
  # - +type+  : :phone | :syllabe | :inversee
  # - +forme+ : forme comparée (le phone, la syllabe, ou la syllabe renversée)
  # - +vers+  : index du vers dans le poème
  # - +debut+, +fin+ : indices ABSOLUS (en phones) du premier/dernier phone
  # - +mot+   : surface du token (mot) contenant l'occurrence (nil si ponctuation)
  # - +partie+ : le mot que compare la pénalité de mot : +mot+, ou, dans un verbe
  #   suivi de pronoms (« voulez-vous »), la partie où s'écrit la voyelle de la
  #   syllabe (PartiesMots)
  # - +lecture+ : pour :inversee, la syllabe telle qu'elle se lit à cet
  #   endroit (l'un des deux sens de +forme+) ; nil pour les autres types
  # - +niveau+ : ce que vaut son mot (NiveauxMots), mis par le critère :echos
  # - +debut_forme+ : première syllabe (indice dans le vers) du verbe à pronoms
  #   dont +partie+ est un morceau ; nil pour tout autre mot (PartiesMots.meme_forme?)
  Unite = Struct.new(:type, :forme, :vers, :debut, :fin, :mot, :lecture, :niveau, :partie, :debut_forme,
                     keyword_init: true)

  # Extraction des unités de répétition d'un poème (voir en-tête).
  module Unites
    module_function

    # Sépare les deux sens d'une forme :inversee (« ʁɛʃ↔ʃɛʁ »).
    SEPARATEUR_INVERSION = '↔'

    # Extrait toutes les occurrences d'unités d'un poème.
    # @param poem [Array<Scansion::Accents::Analyse>]
    # @return [Array<Unite>]
    # @private
    def extraire(poem)
      units = []
      offset = 0 # index absolu (en phones) du début du vers courant
      poem.each_with_index do |analysis, indice_vers|
        units.concat(extraire_vers(analysis, indice_vers, offset))
        offset += Phonemes.nombre(analysis)
      end
      units
    end

    # Index des occurrences par unité : { [type, forme] => [Unite, ...] }.
    # Plus aucun critère ne s'en sert (les échos lisent Inversions depuis 0.8.1) ; les specs, si.
    # @param poem [Array<Scansion::Accents::Analyse>]
    # @return [Hash{Array => Array<Unite>}]
    # @private
    def occurrences(poem)
      extraire(poem).group_by { |u| [u.type, u.forme] }
    end

    # Extrait les unités d'un seul vers.
    # @param analysis [Scansion::Accents::Analyse]
    # @param indice_vers [Integer] index du vers dans le poème
    # @param offset [Integer] index absolu (en phones) du début du vers
    # @return [Array<Unite>]
    def extraire_vers(analysis, indice_vers, offset)
      word_of = table_mots(analysis)
      sons = analysis.sons
      pos = offset
      par_syllabe = sons.each_with_index.map do |son, syl_idx|
        found = unites_du_son(son, sons[syl_idx + 1], indice_vers, pos, word_of[syl_idx])
        pos += son.phones.size
        found
      end
      PartiesMots.noter(par_syllabe, analysis, word_of)
    end

    # Unités portées par une syllabe : chacun de ses phones, la syllabe
    # elle-même, et son inversée (seulement si >= 2 phones et non
    # palindrome — notes §1c).
    # @return [Array<Unite>]
    def unites_syllabes(syl, phones, indice_vers, start, word)
      stop = start + phones.size - 1
      units = phones.each_with_index.map do |phone, k|
        Unite.new(type: :phone, forme: phone, vers: indice_vers, debut: start + k, fin: start + k, mot: word)
      end
      units << Unite.new(type: :syllabe, forme: syl, vers: indice_vers, debut: start, fin: stop, mot: word)
      inversion = unite_inversion(phones, indice_vers, start, word)
      units << inversion if inversion
      units
    end

    # Unités d'une syllabe ; un e caduc ne garde que ses phones. +suivant+
    # (Son de la syllabe suivante) sert à l'inversée prolongée.
    # @private
    def unites_du_son(son, suivant, indice_vers, start, word)
      found = unites_syllabes(son.phones.join, son.phones, indice_vers, start, word)
      return found.select { |u| u.type == :phone } if son.e_caduc

      found + inversion_prolongee(son, suivant, indice_vers, start, word)
    end

    # Inversée de la syllabe prolongée des consonnes d'un e caduc qui la
    # suit (« lɛs » + « tə » -> lɛst), telle qu'on la dit sans le schwa ;
    # rien si la syllabe suivante n'est pas un e caduc ou n'a pas d'attaque.
    # @return [Array<Unite>]
    # @private
    def inversion_prolongee(son, suivant, indice_vers, start, word)
      return [] unless suivant&.e_caduc

      attaque = suivant.phones.take_while { |ph| !Phonemes.voyelle?(ph) }
      return [] if attaque.empty?

      [unite_inversion(son.phones + attaque, indice_vers, start, word)].compact
    end

    # Unité :inversee d'une syllabe, ou nil si l'échange de ses consonnes
    # autour de la voyelle ne change rien (palindrome, syllabe d'un phone,
    # attaque égale à la coda) ou si elle n'a pas de voyelle.
    # @return [Unite, nil]
    # @private
    def unite_inversion(phones, indice_vers, start, word)
      inverse = echange_autour_voyelle(phones)
      return nil if inverse.nil? || inverse == phones

      Unite.new(type: :inversee, forme: forme_inversion(phones), vers: indice_vers, debut: start,
                fin: start + phones.size - 1, mot: word, lecture: phones.join)
    end

    # Lecture inversée : attaque et coda échangées de part et d'autre du
    # noyau, chaque groupe de consonnes gardant son ordre (« stɛl » ->
    # « lɛst », « ʃɛʁ » -> « ʁɛʃ ») ; nil sans voyelle.
    # @param phones [Array<String>]
    # @return [Array<String>, nil]
    # @private
    def echange_autour_voyelle(phones)
      premiere = phones.index { |ph| Phonemes.voyelle?(ph) }
      return nil if premiere.nil?

      derniere = phones.rindex { |ph| Phonemes.voyelle?(ph) }
      phones[(derniere + 1)..] + phones[premiere..derniere] + phones[0...premiere]
    end

    # Forme commune aux deux lectures d'une syllabe : « ʃɛʁ » et « ʁɛʃ » ->
    # « ʁɛʃ↔ʃɛʁ » (les deux lectures triées, jointes par SEPARATEUR_INVERSION).
    # @param phones [Array<String>]
    # @return [String]
    def forme_inversion(phones)
      [phones.join, echange_autour_voyelle(phones).join].sort.join(SEPARATEUR_INVERSION)
    end

    # Les deux sens d'une forme :inversee.
    # @return [Array<String>]
    # @private
    def lectures_inversion(form)
      form.split(SEPARATEUR_INVERSION)
    end

    # Correspondance indice de syllabe -> surface du mot (token scansion).
    # @param analysis [Scansion::Accents::Analyse]
    # @return [Hash{Integer => String}]
    # @private
    def table_mots(analysis)
      analysis.tokens.each_with_object({}) do |t, map|
        next unless t.debut && t.fin

        (t.debut..t.fin).each { |syl_idx| map[syl_idx] = t.surface }
      end
    end

    # Première syllabe du mot de chaque syllabe : { indice => indice de début }.
    # @return [Hash{Integer => Integer}]
    # @private
    def debuts_mots(analysis)
      analysis.tokens.each_with_object({}) do |t, map|
        next unless t.debut && t.fin

        (t.debut..t.fin).each { |i| map[i] = t.debut }
      end
    end

    # @return [Boolean] même mot, ou préfixe commun >= +root_min+ (après
    # normalisation : casse, diacritiques et élision ignorées, « aimer »/« aimés »,
    # « l'amour »/« amour » ; voir normaliser_mot). Un mot grammatical et un
    # mot lexical ne sont jamais le même mot (mot_fonctionnel? : « dans » et
    # « danse », « mais » et « maison », « la » et « là »).
    # — pénalité de mot des rimes, des échos et des insistances (Racines.facteur
    # pour les deux premiers, qui comptent aussi le mot composé).
    # @private
    def identique_ou_derive?(word1, word2, root_min)
      return false if word1.nil? || word2.nil?
      return false if mot_fonctionnel?(word1) != mot_fonctionnel?(word2)

      norm1, norm2 = [word1, word2].map { |w| normaliser_mot(w) }
      norm1 == norm2 || longueur_prefixe_commun(norm1, norm2) >= root_min
    end

    # Mots gardés en mémoire par normaliser_mot et par mot_fonctionnel? : les
    # mêmes mots reviennent d'un vers et d'un poème à l'autre, et chaque
    # critère les redemande. Au-delà, tout est oublié : un processus qui
    # dure (un serveur) ne grossit pas sans fin.
    MEMO_MOTS_MAX = 50_000

    # Ce que normaliser_mot retire : les accents, et les mots élidés en tête d'un
    # token (scansion garde « l'amour » d'un seul tenant), un ou plusieurs
    # (« d'l'eau », « c'qu'il »), devant voyelle ou h : « m'sieur », « p'tit »,
    # « presqu'île » et « aujourd'hui » restent entiers.
    HORS_FORME = /\p{Mn}|\A(?:(?:[cdjlmnst]|(?:jus|lors|puis|quoi)?qu)')+(?=[aeiouyhœæ])/

    # Normalise une surface de mot pour la comparaison : minuscules, sans
    # accents, apostrophe droite, sans l'élision (« L’Été » -> « ete »).
    # @return [String] gelée
    # @private
    def normaliser_mot(word)
      memoriser(:normalises, word) { word.unicode_normalize(:nfd).downcase.tr('’', "'").gsub(HORS_FORME, '').freeze }
    end

    # Ce que le bloc dit de +word+, calculé une fois (voir MEMO_MOTS_MAX).
    def memoriser(table, word)
      memo = (@memo ||= {})[table] ||= {}
      memo.fetch(word) do
        memo.clear if memo.size >= MEMO_MOTS_MAX
        memo[word] = yield
      end
    end

    # Longueur du préfixe commun de deux chaînes.
    def longueur_prefixe_commun(first, second)
      n = [first.size, second.size].min
      (0...n).find { |i| first[i] != second[i] } || n
    end

    # Fragments clitiques (miroir de la liste privée de scansion) : en français,
    # une partie d'une lettre ne peut être qu'un clitique (l', n', d'…).
    FRAGMENTS_CLITIQUES = %w[c d j l m n s t].freeze

    # @return [Boolean] mot fonctionnel : toutes ses parties sont dans
    # Scansion::Accents::MOTS_FONCTIONNELS ou un fragment clitique
    # (« n'est » oui, « l'ombre » non, « qu'amer » non).
    def mot_fonctionnel?(word)
      return false if word.nil?

      memoriser(:fonctionnels, word) do
        parts = word.downcase.split(/['’-]/).reject(&:empty?)
        !parts.empty? && parts.all? do |part|
          FRAGMENTS_CLITIQUES.include?(part) || Scansion::Accents::MOTS_FONCTIONNELS.key?(part)
        end
      end
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :extraire_vers, :unites_syllabes, :forme_inversion, :longueur_prefixe_commun, :memoriser
  end
end

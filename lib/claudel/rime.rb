# frozen_string_literal: true

require_relative 'phonemes'

module Claudel
  # La rime d'une position (critères :rimes et :echos), au sens du vers
  # français : la voyelle de la syllabe et ce qui la suit, sans l'attaque
  # (« âtre » et « grisâtres » : /atʁ/). Une voyelle finale seule prend la
  # consonne qui la précède (« blés »/« mêlés » : /le/), pour atteindre le
  # minimum de phones. Le w de « oi » fait partie de la voyelle : « soir »
  # (/waʁ/) rime avec « miroir », pas avec « regard » (/aʁ/), ni « roi » avec
  # « déjà » ; les poètes les tiennent à part, alors qu'ils riment « fière »
  # et « père » (le j reste hors de la rime).
  # @private
  module Rime
    module_function

    # Voyelles qui font « oi » après un w.
    VOYELLES_OI = %w[a ɑ].freeze

    # @param phones_vers [Array<String>] phones du vers
    # @param debut [Integer] indice du premier phone de la syllabe
    # @param taille [Integer] nombre de phones de la syllabe
    # @param min [Integer] phones au moins (phones_min)
    # @return [String] la forme, phones joints
    def forme(phones_vers, debut, taille, min)
      syllabe = phones_vers[debut, taille]
      noyau = syllabe.index { |ph| Phonemes.voyelle?(ph) } || 0
      noyau -= 1 if oi?(syllabe, noyau)
      return syllabe[noyau..].join if taille - noyau >= min

      fin = debut + taille
      phones_vers[[fin - min, 0].max...fin].join
    end

    # @return [Boolean] la voyelle d'indice +noyau+ suit-elle un w (« oi ») ?
    def oi?(syllabe, noyau)
      noyau.positive? && syllabe[noyau - 1] == 'w' && VOYELLES_OI.include?(syllabe[noyau])
    end

    # Indices (en phones) du début de chaque syllabe d'un vers.
    # @param phones_syl [Array<Array<String>>] phones de chaque syllabe
    # @return [Array<Integer>]
    def debuts_syllabes(phones_syl)
      phones_syl.each_with_object([0]) { |ps, acc| acc << (acc.last + ps.size) }[0...-1]
    end

    # Voyelle finale d'une syllabe ouverte (qui finit par sa voyelle), pour
    # les rimes pauvres (« aimé »/« pensé » : /e/) ; nil si la syllabe finit
    # par une consonne, ou par un schwa (toutes les finales féminines
    # rimeraient).
    # @param phones_vers [Array<String>] phones du vers
    # @param debut [Integer] indice du premier phone de la syllabe
    # @param taille [Integer] nombre de phones de la syllabe
    # @return [String, nil] « wa » pour « oi »
    def voyelle_finale(phones_vers, debut, taille)
      derniere = phones_vers[debut + taille - 1]
      return nil if taille.zero? || derniere.nil? || derniere == 'ə' || !Phonemes.voyelle?(derniere)

      oi?(phones_vers[debut, taille], taille - 1) ? "w#{derniere}" : derniere
    end

    # Phones communs à la fin de deux suites : 4 pour « chanté »/« enchanté »
    # (/ʃɑ̃te/), 2 pour « chanté »/« porté » (/te/).
    # @param une [Array<String>]
    # @param autre [Array<String>]
    # @return [Integer]
    def suffixe_commun(une, autre)
      n = 0
      n += 1 while n < une.size && n < autre.size && une[-1 - n] == autre[-1 - n]
      n
    end

    # Méthode interne à ce module : jamais appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :oi?
  end
end

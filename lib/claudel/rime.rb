# frozen_string_literal: true

require_relative 'phonemes'

module Claudel
  # La rime d'une position (critère 2), au sens du vers français : la voyelle
  # de la syllabe et ce qui la suit, sans l'attaque (« âtre » et « grisâtres » :
  # /atʁ/). Une voyelle finale seule prend la consonne qui la précède
  # (« blés »/« mêlés » : /le/), pour atteindre le minimum de phones.
  module Rime
    module_function

    # @param phones_vers [Array<String>] phones du vers
    # @param debut [Integer] indice du premier phone de la syllabe
    # @param taille [Integer] nombre de phones de la syllabe
    # @param min [Integer] phones au moins (phones_min)
    # @return [String] la forme, phones joints
    def forme(phones_vers, debut, taille, min)
      syllabe = phones_vers[debut, taille]
      noyau = syllabe.index { |ph| Phonemes.voyelle?(ph) } || 0
      return syllabe[noyau..].join if taille - noyau >= min

      fin = debut + taille
      phones_vers[[fin - min, 0].max...fin].join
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
  end
end

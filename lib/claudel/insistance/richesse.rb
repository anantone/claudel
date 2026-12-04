# frozen_string_literal: true

module Claudel
  module Insistance
    # Richesse d'une occurrence (voir insistance.rb, étape 5) : ce qu'elle
    # partage de plus que le son de l'insistance avec une autre occurrence,
    # comme une rime est plus riche.
    module Richesse
      module_function

      # Le plus de parties de syllabe que l'occurrence +rang+ (indice dans
      # +emplacements+) partage avec une autre des +idx+.
      # @param slot [Symbol] :voyelle ou :consonne
      # @return [Integer]
      def de(emplacements, idx, rang, slot)
        (idx - [rang]).map { |j| partage(emplacements[rang], emplacements[j], slot) }.max || 0
      end

      # Parties communes à deux syllabes, hors celle qui porte le son : pour
      # une assonance, la coda et l'attaque (« fleurs / senteurs » : 1,
      # « odeurs / splendeur » : 2, « deur ») ; pour une allitération, la
      # voyelle et la coda (« pourpre / pourprée » : 1).
      def partage(une, autre, slot)
        parties = slot == :voyelle ? %i[coda attaque] : %i[v coda]
        parties.count { |partie| !Array(une[partie]).empty? && une[partie] == autre[partie] }
      end
    end
  end
end

# frozen_string_literal: true

module Claudel
  module Insistance
    # Richesse d'une occurrence (voir insistance.rb, étape 5) : ce qu'elle
    # partage de plus que le son de l'insistance avec une autre occurrence,
    # comme une rime est plus riche.
    # @private
    module Richesse
      # Parties de syllabe comparées, hors celle qui porte le son.
      PARTIES = { voyelle: %i[coda attaque], consonne: %i[v coda] }.freeze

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
        parties_de(slot).count { |partie| !Array(une[partie]).empty? && une[partie] == autre[partie] }
      end

      # Richesse de chacune des occurrences +idx+ : { indice => .de(…) }, en
      # une passe. Les parties sont comptées, pas comparées deux à deux : une
      # insistance fondue de proche en proche compte des centaines d'occurrences.
      # @return [Hash{Integer => Integer}]
      def toutes(emplacements, idx, slot)
        cles = idx.to_h { |i| [i, parties_de(slot).map { |partie| pleine(emplacements[i][partie]) }] }
        par_partie, par_paire = compter(cles.values)
        cles.transform_values { |cle| richesse(cle, par_partie, par_paire) }
      end

      # [occurrences de chaque partie, selon son rang ; occurrences de chaque
      # paire de parties toutes deux pleines]
      def compter(cles)
        par_partie = [Hash.new(0), Hash.new(0)]
        cles.each { |cle| cle.each_with_index { |valeur, k| par_partie[k][valeur] += 1 if valeur } }
        [par_partie, cles.select(&:all?).tally]
      end

      # 2 : une autre occurrence a les deux parties ; 1 : l'une des deux ; 0.
      def richesse(cle, par_partie, par_paire)
        return 2 if cle.all? && par_paire[cle] > 1

        cle.each_with_index.any? { |valeur, k| valeur && par_partie[k][valeur] > 1 } ? 1 : 0
      end

      def parties_de(slot) = PARTIES.fetch(slot, PARTIES[:consonne])

      # La partie, ou nil si elle est vide : rien à partager.
      def pleine(partie) = Array(partie).empty? ? nil : partie

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :partage, :compter, :richesse, :parties_de, :pleine
    end
  end
end

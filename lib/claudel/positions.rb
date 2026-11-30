# frozen_string_literal: true

#
# positions.rb — positions remarquables d'un vers (notes §3), utilisées par
# les critères des rimes et des échos : fin de vers, césure, fins de
# groupes rythmiques (accent de phrase ˈ, accent de mot ˌ).
#

module Claudel
  # Positions remarquables d'un vers (voir en-tête).
  module Positions
    module_function

    # Classe de chaque position remarquable d'un vers :
    # fin de vers (toujours), césure (vers classique de longueur paire ->
    # milieu, comme indice_cesure en 8/12 ; pas de césure en vers
    # contemporain), fins de groupes ˈ et ˌ.
    # Priorité : fin de vers > césure > groupe.
    # @param analysis [Scansion::Accents::Analyse]
    # @return [Hash{Integer => Symbol}] indice de syllabe -> classe
    def classes(analysis)
      n = analysis.syllabes.size
      return {} if n.zero? # vers sans syllabes (ex. « _13/11/2008_ » mal phonétisé)

      classes = { n - 1 => :fin_de_vers }
      ajouter_cesure(classes, n) unless analysis.respond_to?(:regime) && analysis.regime == :contemporain
      ajouter_fins_de_groupe(classes, analysis)
      classes
    end

    def ajouter_cesure(classes, size)
      return unless size.even? && size >= 2

      caesura = (size / 2) - 1
      classes[caesura] = :cesure if caesura != size - 1
    end

    def ajouter_fins_de_groupe(classes, analysis)
      (analysis.accents + analysis.accents_mots).uniq.each { |i| classes[i] ||= :groupe }
    end
  end
end

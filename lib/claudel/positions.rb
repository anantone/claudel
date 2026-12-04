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
    # fin de vers (toujours), césure (vers classique seulement, à la place que
    # lui donne scansion, Analyse#cesure : 6+6 de l'alexandrin, 4+6 ou 5+5 du
    # décasyllabe, aucune jusqu'à 8 syllabes — et seulement si un groupe
    # rythmique s'y arrête : une césure traversée par un groupe ou tombée
    # dans un mot n'est pas une position forte), fins de
    # groupes ˈ et ˌ.
    # Priorité : fin de vers > césure > groupe.
    # @param analysis [Scansion::Accents::Analyse]
    # @return [Hash{Integer => Symbol}] indice de syllabe -> classe
    def classes(analysis)
      n = analysis.syllabes.size
      return {} if n.zero? # vers sans syllabes (ex. « _13/11/2008_ » mal phonétisé)

      classes = { n - 1 => :fin_de_vers }
      ajouter_cesure(classes, analysis) unless analysis.respond_to?(:regime) && analysis.regime == :contemporain
      ajouter_fins_de_groupe(classes, analysis)
      classes
    end

    def ajouter_cesure(classes, analysis)
      caesura = analysis.cesure if analysis.respond_to?(:cesure)
      return if caesura.nil? || caesura >= analysis.syllabes.size - 1
      return unless fin_de_groupe?(analysis, caesura)

      classes[caesura] = :cesure
    end

    # Un groupe rythmique finit-il sur la syllabe d'indice +syllabe+ ?
    # (Groupe#fin : coupe d'une lecture imposée comprise, « ˈlɛ |-sə »)
    def fin_de_groupe?(analysis, syllabe)
      analysis.groupes.to_a.any? { |g| g.fin == syllabe }
    end

    def ajouter_fins_de_groupe(classes, analysis)
      (analysis.accents + analysis.accents_mots).uniq.each { |i| classes[i] ||= :groupe }
    end
  end
end

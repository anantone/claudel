# frozen_string_literal: true

#
# positions.rb — positions remarquables d'un vers (notes §3), utilisées par
# les critères des rimes et des échos : fin de vers, césure, fins de
# groupes rythmiques (accent de phrase ˈ, accent de mot ˌ).
#

module Claudel
  # Positions remarquables d'un vers (voir en-tête).
  # @private
  module Positions
    module_function

    # Classe de chaque position remarquable d'un vers :
    # fin de vers (toujours ; la syllabe d'avant si le vers finit sur un e
    # caduc prononcé, « vi.lə »), césure (vers classique seulement, à la place que
    # lui donne scansion : 6//6 de l'alexandrin, 4//4 de l'octosyllabe, 7//7
    # du vers de 14 — et seulement si un groupe rythmique s'y arrête : une
    # césure traversée par un groupe ou tombée dans un mot n'est pas une
    # position forte), fins de groupes ˈ et ˌ. En vers contemporain, la
    # césure 7//7 (Scansion::Accents::CESURES_TOUS_REGIMES) reste une fin de
    # groupe : elle y pèse autant (0.7), et une classe :cesure demanderait un
    # poids contemporain nouveau, donc des calibrations refaites.
    # Priorité : fin de vers > césure > groupe.
    # @param analysis [Scansion::Accents::Analyse]
    # @return [Hash{Integer => Symbol}] indice de syllabe -> classe
    def classes(analysis)
      n = analysis.syllabes.size
      return {} if n.zero? # vers sans syllabes (ex. « _13/11/2008_ » mal phonétisé)

      classes = { fin_de_vers(analysis, n) => :fin_de_vers }
      ajouter_cesure(classes, analysis) unless analysis.regime == :contemporain
      ajouter_fins_de_groupe(classes, analysis)
      classes
    end

    # Indice de la dernière syllabe qui n'est pas un e caduc.
    def fin_de_vers(analysis, taille)
      taille > 1 && analysis.sons[taille - 1]&.e_caduc ? taille - 2 : taille - 1
    end

    def ajouter_cesure(classes, analysis)
      size = analysis.syllabes.size
      caesura = Scansion::Accents::CESURES[size]
      return if caesura.nil? || caesura == size - 1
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

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :fin_de_vers, :ajouter_cesure, :fin_de_groupe?, :ajouter_fins_de_groupe
  end
end

# frozen_string_literal: true

module Claudel
  module Insistance
    # Poids des occurrences d'une insistance (voir insistance.rb, étape 5).
    # @private
    class Poids
      # Mot pas encore vu (nil : vu, sans mot).
      ABSENT = Object.new.freeze
      private_constant :ABSENT

      # @param emplacements [Array<Emplacement>] positions du poème
      # @param cfg [Hash] réglages (poids_accent, poids_initiale, poids_richesse)
      # @param facteur_mot [#call] (mot1, mot2) -> 1.0 ou pénalité de mot
      def initialize(emplacements, cfg, facteur_mot)
        @emplacements = emplacements
        @cfg = cfg
        @facteur_mot = facteur_mot
        @facteurs = {}
      end

      # Poids d'une occurrence : 1, plus l'accent, plus le début de mot.
      # @param emplacement [Emplacement]
      def occurrence(emplacement)
        1.0 + (emplacement.accent ? @cfg[:poids_accent] : 0.0) + (emplacement.initiale ? @cfg[:poids_initiale] : 0.0)
      end

      # Poids moyen des occurrences d'une insistance candidate ; une
      # occurrence dont le mot répète un mot précédent de l'insistance est
      # pénalisée (pas une autre syllabe du même mot) ; une occurrence plus
      # riche (Richesse) pèse plus.
      # @param cand [Hash] candidate { idx:, emplacement: }
      def insistance(cand)
        richesses = Richesse.toutes(@emplacements, cand[:idx], cand[:emplacement])
        vus = {} # id_mot => mot
        nombre = Hash.new(0) # mot => mots (id_mot) déjà vus
        poids = cand[:idx].map { |i| poids_dans(@emplacements[i], richesses[i], vus, nombre) }
        poids.sum / poids.size
      end

      private

      # Poids d'une occurrence dans son insistance, son mot noté ensuite parmi les mots vus.
      def poids_dans(emplacement, richesse, vus, nombre)
        penalite = penalite_mot(vus, nombre, emplacement)
        noter(vus, nombre, emplacement)
        occurrence(emplacement) * penalite * (1.0 + (@cfg[:poids_richesse] * richesse))
      end

      # Plus petite pénalité du mot de +emplacement+ face aux mots déjà vus,
      # hors le sien (1.0 sinon). Par mot distinct, pas par occurrence : une
      # insistance fondue de proche en proche en compte des centaines.
      def penalite_mot(vus, nombre, emplacement)
        propre = vus.fetch(emplacement.id_mot, ABSENT)
        facteurs = nombre.filter_map do |mot, n|
          facteur_paire(mot, emplacement.partie) if n > (mot == propre ? 1 : 0) # un AUTRE mot le porte
        end
        facteurs.min || 1.0
      end

      # Le mot de +emplacement+ compte désormais parmi les mots vus.
      def noter(vus, nombre, emplacement)
        ancien = vus.fetch(emplacement.id_mot, ABSENT)
        return unless ancien.equal?(ABSENT) || ancien.nil?

        nombre[ancien] -= 1 unless ancien.equal?(ABSENT)
        vus[emplacement.id_mot] = emplacement.partie
        nombre[emplacement.partie] += 1
      end

      # Facteur de mot répété, calculé une fois par paire de mots.
      def facteur_paire(mot1, mot2) = (@facteurs[mot1] ||= {})[mot2] ||= @facteur_mot.call(mot1, mot2)
    end
  end
end

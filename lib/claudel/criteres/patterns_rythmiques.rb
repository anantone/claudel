# frozen_string_literal: true

require_relative '../criteres'

module Claudel
  module Criteres
    # Critère 3 — patterns rythmiques (notes §4) : la répétition a une valeur
    # en soi. Par vers : Rythme.signature + Rythme.score (régularité interne).
    # Par poème : récurrence des signatures entre vers (la signature dominante
    # répétée rapporte +1 par vers au-delà du premier).
    module PatternsRythmiques
      NOM = :patterns_rythmiques

      # Points de départ — surchargeables via config.
      DEFAUTS = {
        bonus_vers: 1.0, # poids du score de régularité de chaque vers
        bonus_recurrence: 1.0 # poids de chaque répétition de la signature dominante
      }.freeze

      class << self
        def cle = NOM

        def poids_par_defaut(_regime = nil) = 1.0

        # @param poem [Array<Scansion::Accents::Analyse>]
        # @param config [Hash] surcharges de DEFAUTS
        # @return [Float] score brut
        def score_brut(poem, config = {})
          cfg = Criteres.fusionner_reglages(DEFAUTS, config)
          signatures = poem.map { |analysis| Scansion::Rythme.signature(analysis) }
          (cfg[:bonus_vers] * scores_vers(signatures)) + (cfg[:bonus_recurrence] * recurrence(signatures))
        end

        # Somme des scores de régularité (Rythme.score) de chaque vers.
        def scores_vers(signatures)
          signatures.sum { |sig| Scansion::Rythme.score(sig) }
        end

        # Nombre de vers au-delà du premier partageant la signature dominante.
        def recurrence(signatures)
          [signatures.tally.values.max.to_i - 1, 0].max
        end
      end
    end

    enregistrer(PatternsRythmiques)
  end
end

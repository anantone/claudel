# frozen_string_literal: true

require_relative '../criteres'

module Claudel
  module Criteres
    # Critère 3 — patterns rythmiques (notes §4) : la répétition a une valeur
    # en soi. Par vers : Rythme.signature_mesures + Rythme.score (régularité
    # interne) ; une mesure va d'un accent au suivant, le e posttonique
    # ouvrant la suivante (scansion, règle 3.5 e).
    # Par poème : récurrence des signatures entre vers (la signature dominante
    # répétée rapporte +1 par vers au-delà du premier).
    module PatternsRythmiques
      NOM = :patterns_rythmiques

      # Points de départ — surchargeables via config.
      DEFAUTS = {
        bonus_vers: 1.0, # poids du score de régularité de chaque vers
        bonus_recurrence: 1.0 # poids de chaque répétition de la signature dominante
      }.freeze

      # Un motif rythmique qui rapporte au score (voir .expliquer) :
      # - +type+      : :vers (régularité interne d'un vers) ou :recurrence
      #                 (signature dominante reprise de vers en vers) ;
      # - +signature+ : tailles des mesures (Rythme.signature_mesures) ;
      # - +vers+      : indices des vers qui la portent (un seul pour :vers) ;
      # - +valeur+    : Rythme.score de la signature (:vers), nombre de reprises
      #                 au-delà du premier vers (:recurrence) ;
      # - +total+     : apport au score brut (valeur × bonus).
      Motif = Struct.new(:type, :signature, :vers, :valeur, :total, keyword_init: true)

      class << self
        def cle = NOM

        def poids_par_defaut(_regime = nil) = 1.0

        # @param poem [Array<Scansion::Accents::Analyse>]
        # @param config [Hash] surcharges de DEFAUTS
        # @return [Float] score brut
        def score_brut(poem, config = {})
          expliquer(poem, config).sum(&:total)
        end

        # Motifs qui font le score brut : un par vers régulier (score de
        # régularité > 0), plus la récurrence de la signature dominante si elle
        # revient. Leurs totaux font le score brut.
        # @return [Array<Motif>] du plus fort au plus faible
        def expliquer(poem, config = {})
          cfg = Criteres.fusionner_reglages(DEFAUTS, config)
          signatures = poem.map { |analysis| Scansion::Rythme.signature_mesures(analysis) }
          motifs = motifs_vers(signatures, cfg[:bonus_vers])
          rec = motif_recurrence(signatures, cfg[:bonus_recurrence])
          motifs << rec if rec
          motifs.sort_by { |m| [-m.total, m.vers.first] }
        end

        # Somme des scores de régularité (Rythme.score) de chaque vers.
        def scores_vers(signatures)
          signatures.sum { |sig| Scansion::Rythme.score(sig) }
        end

        # Nombre de vers au-delà du premier partageant la signature dominante.
        def recurrence(signatures)
          [signatures.tally.values.max.to_i - 1, 0].max
        end

        private

        def motifs_vers(signatures, bonus)
          signatures.each_with_index.filter_map do |sig, i|
            score = Scansion::Rythme.score(sig)
            next unless score.positive?

            Motif.new(type: :vers, signature: sig, vers: [i], valeur: score, total: bonus * score)
          end
        end

        # La signature dominante (à égalité, la première du poème) et ses vers.
        def motif_recurrence(signatures, bonus)
          return nil if signatures.empty?

          sig, count = signatures.tally.max_by { |_, c| c }
          return nil if count < 2

          vers = signatures.each_index.select { |i| signatures[i] == sig }
          Motif.new(type: :recurrence, signature: sig, vers: vers, valeur: count - 1, total: bonus * (count - 1))
        end
      end
    end

    enregistrer(PatternsRythmiques)
  end
end

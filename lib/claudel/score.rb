# frozen_string_literal: true

require_relative 'phonemes'
require_relative 'criteres'

module Claudel
  # Résultat du scoring d'un poème (voir Claudel.score).
  # - +score+        : score global de densité phonétique (combinaison pondérée)
  # - +total_phones+ : longueur du poème en phones (normalisation, notes §5)
  # - +vers+         : nombre de vers
  # - +criteres+     : { nom => { brut:, densite:, poids:, repetitions:, centre_reduit: } }
  #   (+repetitions+ = détail (.expliquer) du critère, nil s'il n'en a pas — évite
  #   de le recalculer côté CLI ; +centre_reduit+ = densité centrée réduite,
  #   nil sans calibration)
  # - +calibre+      : true si +score+ combine des densités centrées réduites
  ResultatScore = Struct.new(:score, :total_phones, :vers, :criteres, :calibre, keyword_init: true)

  class << self
    # Score global de « densité phonétique » d'un poème (notes §5).
    #
    # Chaque critère enregistré produit un score brut, normalisé en densité
    # (brut / nombre total de phones du poème — lignes très variables du
    # contemporain), puis combiné : score = Σ poids·densité / Σ poids.
    # Les poids se règlent via config[:poids_criteres][nom_critère] (notes §5) ;
    # chaque critère reçoit aussi +config+ entier pour ses propres réglages.
    #
    # Avec config[:calibration] (une Claudel::Calibration), chaque densité est
    # d'abord centrée-réduite sur le corpus de calibration : le score se lit
    # alors en écarts-types (0 = poème moyen du corpus), et les poids ont le
    # même sens pour tous les critères (voir calibration.rb).
    #
    # @param input [Array<String>, Array<Scansion::Accents::Analyse>] vers ou analyses
    # @param mode [Symbol] :auto (défaut), :classique ou :contemporain (si vers donnés)
    # @param registre [Symbol] :soutenu (défaut) ou :parle (si vers donnés)
    # @param config [Hash] ex. { poids_criteres: { rimes: 2.0 }, proximite_lambda: 60 }
    # @return [ResultatScore]
    def score(input, mode: :auto, config: {}, registre: :soutenu)
      poem = input.first.is_a?(String) ? analyser(input, mode: mode, registre: registre) : input
      total_phones = poem.sum { |analysis| Phonemes.de_syllabes(analysis.syllabes).size }
      details = details_criteres(poem, total_phones, config)
      construire_resultat(poem, total_phones, details, config[:calibration])
    end

    # @param calibration [Calibration, nil]
    # @return [ResultatScore]
    def construire_resultat(poem, total_phones, details, calibration)
      centrer_reduire(details, calibration) if calibration
      calibrated = !calibration.nil?
      ResultatScore.new(score: combiner(details, calibre: calibrated), total_phones: total_phones,
                        vers: poem.size, criteres: details, calibre: calibrated)
    end

    # Détail par critère : score brut, densité (brut / phones du poème), poids,
    # et répétitions détaillées si le critère expose .expliquer (calcul unique).
    # @return [Hash{Symbol => Hash}]
    def details_criteres(poem, total_phones, config)
      weights = config[:poids_criteres] || {}
      regime = regime_du_poeme(poem)
      Criteres.tous.to_h do |criterion|
        reps = criterion.respond_to?(:expliquer) ? criterion.expliquer(poem, config) : nil
        raw = reps ? reps.sum(&:total) : criterion.score_brut(poem, config)
        weight = weights.fetch(criterion.cle, criterion.poids_par_defaut(regime))
        density = total_phones.positive? ? raw / total_phones : 0.0
        [criterion.cle, { brut: raw, densite: density, poids: weight, repetitions: reps, centre_reduit: nil }]
      end
    end

    # Régime du poème (celui de ses vers, que scansion résout pour tout le
    # poème) : :contemporain ou :classique ; nil si inconnu.
    def regime_du_poeme(poem)
      poem.find { |analysis| analysis.respond_to?(:regime) && analysis.regime }&.regime
    end

    # Ajoute à chaque critère sa densité centrée réduite (+centre_reduit+).
    # @param calibration [Calibration]
    def centrer_reduire(details, calibration)
      details.each { |key, detail| detail[:centre_reduit] = calibration.centrer_reduire(key, detail[:densite]) }
    end

    # Combinaison pondérée : Σ poids·valeur / Σ poids, où valeur = densité,
    # ou densité centrée réduite si +calibre+.
    def combiner(details, calibre: false)
      total_weight = details.values.sum { |d| d[:poids] }
      return 0.0 unless total_weight.positive?

      value = calibre ? :centre_reduit : :densite
      details.values.sum { |d| d[:poids] * d[value] } / total_weight
    end
  end
end

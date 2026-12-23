# frozen_string_literal: true

require_relative 'phonemes'
require_relative 'criteres'
require_relative 'par_vers'

module Claudel
  # Résultat du scoring d'un poème (voir Claudel.score).
  # - +score+        : score global de densité phonétique (combinaison pondérée) ;
  #   nil pour un poème sans aucun son (vide, ou fait de ponctuation : « *** »),
  #   qui n'a rien à mesurer
  # - +total_phones+ : longueur du poème en phones (normalisation, notes §5)
  # - +vers+         : nombre de vers
  # - +longueur_vers+ : longueur médiane des vers, en syllabes (vers vides
  #   exclus ; nil s'il n'y en a aucun) : la calibration y rapporte le rythme
  #   (Calibration::AJUSTES_LONGUEUR)
  # - +regime+       : régime du poème (:classique, :contemporain ; nil si
  #   inconnu) : Calibration.ajuster y reconnaît un corpus classique, dont
  #   le rythme n'est pas ajusté à la longueur des vers
  # - +criteres+     : { nom => { brut:, densite:, poids:, poids_defaut:, repetitions:, centre_reduit:,
  #   centile: } }
  #   (+repetitions+ = détail (.expliquer) du critère, nil s'il n'en a pas — évite
  #   de le recalculer côté CLI ; +poids_defaut+ = true si le poids est celui
  #   du critère pour ce régime ; +centre_reduit+ = densité centrée réduite,
  #   nil sans calibration ; +centile+ = rang centile de la densité dans le
  #   corpus de calibration, 0 à 100, nil sans calibration ou sans centiles ;
  #   tous deux nil pour un poème sans son)
  # - +calibre+      : true si +score+ combine des densités centrées réduites
  # - +centile+      : rang centile du score dans le corpus de calibration ;
  #   nil sans calibration, sans centiles, si un poids n'est pas le défaut
  #   ou si le poème n'a pas de son
  # - +par_vers+     : apport de chaque vers, un Hash par vers dans l'ordre du
  #   poème : +criteres+ = { critère => part du score brut }, +valeur+ = part
  #   du score dans son unité (voir par_vers.rb)
  ResultatScore = Struct.new(:score, :total_phones, :vers, :criteres, :calibre, :centile, :par_vers,
                             :longueur_vers, :regime, keyword_init: true)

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
    # Un poème sans aucun son (vide, ou de la ponctuation seule) n'a pas de
    # score : +score+ et les centres-réduits valent nil. Centrées-réduites,
    # ses densités nulles le donnaient très en dessous de tout corpus (−2σ
    # face à la calibration de référence) ; Calibration.ajuster l'écarte déjà.
    #
    # @param input [Array<String>, Array<Scansion::Accents::Analyse>] vers ou analyses
    # @param mode [Symbol] :auto (défaut), :classique ou :contemporain (si vers donnés)
    # @param registre [Symbol] :soutenu (défaut) ou :parle (si vers donnés)
    # @param nombres [Symbol, nil] lecture des nombres en chiffres, :prudente
    #   ou :tous (si vers donnés ; voir Claudel.analyser)
    # @param config [Hash] ex. { poids_criteres: { rimes: 2.0 }, proximite_lambda: 60 }
    #   (réglages connus et leurs valeurs : voir Reglages)
    #
    # @return [ResultatScore]
    # @raise [ReglageInvalide] réglage inconnu ou d'un autre genre que celui attendu
    # @raise [ArgumentError] si +input+ n'est pas une liste
    # @raise [HorsDePortee] poème que claudel ne sait pas lire (voir Portee) ;
    #   levée avant toute scansion si des vers sont donnés
    def score(input, mode: :auto, config: {}, registre: :soutenu, nombres: nil)
      Reglages.verifier(config)
      verifier_poeme(input)
      Portee.verifier(input.map { |v| v.is_a?(String) ? v : v.texte.to_s })
      poem = input.first.is_a?(String) ? analyser(input, mode: mode, registre: registre, nombres: nombres) : input
      total_phones = poem.sum { |analysis| Phonemes.nombre(analysis) }
      details = details_criteres(poem, total_phones, config)
      construire_resultat(poem, total_phones, details, config[:calibration])
    end

    private

    def verifier_poeme(input)
      return if input.is_a?(Array)

      raise ArgumentError, 'poème : une liste de vers (Array<String>) ou d’analyses de scansion attendue, ' \
                           "reçu un objet #{input.class}"
    end

    # @param calibration [Calibration, nil]
    # @return [ResultatScore]
    def construire_resultat(poem, total_phones, details, calibration)
      longueur = longueur_vers(poem)
      score, centile = total_phones.positive? ? score_et_centile(details, calibration, longueur) : [nil, nil]
      ResultatScore.new(score: score, total_phones: total_phones, vers: poem.size, criteres: details,
                        calibre: !calibration.nil?, centile: centile, longueur_vers: longueur,
                        regime: regime_du_poeme(poem),
                        par_vers: par_vers(details, poem.size, total_phones, calibration, longueur))
    end

    # Longueur médiane des vers non vides, en syllabes ; nil sans vers.
    def longueur_vers(poem)
      tailles = poem.map { |analysis| analysis.syllabes.to_a.size }.reject(&:zero?).sort
      return nil if tailles.empty?

      (tailles[(tailles.size - 1) / 2] + tailles[tailles.size / 2]) / 2.0
    end

    # [score, centile] d'un poème qui a des sons ; centre-réduit ses densités
    # s'il y a une calibration.
    def score_et_centile(details, calibration, longueur)
      centrer_reduire(details, calibration, longueur) if calibration
      score = combiner(details, calibre: !calibration.nil?)
      centile = calibration&.centile_score(score) if details.values.all? { |d| d[:poids_defaut] }
      [score, centile]
    end

    # Détail par critère : score brut, densité (brut / phones du poème), poids,
    # et répétitions détaillées si le critère expose .expliquer (calcul unique).
    # @return [Hash{Symbol => Hash}]
    def details_criteres(poem, total_phones, config)
      weights = Criteres.renommer_cles(config[:poids_criteres] || {})
      regime = regime_du_poeme(poem)
      Criteres.tous.to_h do |criterion|
        weight = weights.fetch(criterion.cle, criterion.poids_par_defaut(regime))
        detail = detail_critere(criterion, poem, config, total_phones)
        [criterion.cle, detail.merge(poids: weight, poids_defaut: !weights.key?(criterion.cle))]
      end
    end

    def detail_critere(criterion, poem, config, total_phones)
      reps = criterion.respond_to?(:expliquer) ? criterion.expliquer(poem, config) : nil
      raw = reps ? reps.sum(&:total) : criterion.score_brut(poem, config)
      # fdiv : un critère ajouté (Criteres.enregistrer) peut rendre un brut entier
      density = total_phones.positive? ? raw.fdiv(total_phones) : 0.0
      { brut: raw, densite: density, repetitions: reps, centre_reduit: nil, centile: nil }
    end

    # Régime du poème (celui de ses vers, que scansion résout pour tout le
    # poème) : :contemporain ou :classique ; nil si inconnu.
    def regime_du_poeme(poem)
      poem.find(&:regime)&.regime
    end

    # Ajoute à chaque critère sa densité centrée réduite (+centre_reduit+) et
    # son rang centile dans le corpus (+centile+, nil sans centiles), le
    # rythme rapporté à la longueur des vers si la calibration l'ajuste.
    # @param calibration [Calibration]
    # @param longueur [Float, nil] longueur médiane des vers
    def centrer_reduire(details, calibration, longueur)
      details.each do |key, detail|
        detail[:centre_reduit] = calibration.centrer_reduire(key, detail[:densite], longueur)
        detail[:centile] = calibration.centile(key, detail[:densite], longueur)
      end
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

# frozen_string_literal: true

module Claudel
  class << self
    private

    # Apport de chaque vers au score (ResultatScore#par_vers, calculé par
    # Claudel.score) : chaque paire d'un écho ou d'une rime donne la moitié de
    # sa contribution à chacun de ses deux vers ; une insistance, ou un motif
    # rythmique, se partage à parts égales entre ses occurrences (ses vers).
    # Par vers :
    # - +criteres+ : { critère => part du score brut } (la somme sur les vers
    #   redonne le brut du critère) ;
    # - +valeur+   : part du score, dans son unité (densité, ou écarts-types
    #   avec calibration) : Σ poids·brut/(phones·écart-type) / Σ poids. Sans
    #   calibration, la somme des valeurs est le score ; avec, non : la
    #   moyenne du corpus, retranchée au poème entier, ne revient à aucun vers.
    # @param details [Hash] détail par critère (voir ResultatScore#criteres)
    # @param calibration [Calibration, nil]
    # @return [Array<Hash>] un par vers, dans l'ordre du poème
    def par_vers(details, nb_vers, total_phones, calibration = nil, longueur = nil)
      parts = details.transform_values { |d| repartir(d[:repetitions], nb_vers) }
      echelles = echelles_par_vers(details, total_phones, calibration, longueur)
      Array.new(nb_vers) do |i|
        criteres = parts.transform_values { |p| p[i] }
        { criteres: criteres, valeur: criteres.sum { |key, brut| brut * echelles[key] } }
      end
    end

    # Score brut d'un critère réparti entre les vers (voir .par_vers).
    # @param reps [Array, nil] répétitions ou motifs (.expliquer)
    # @return [Array<Float>]
    def repartir(reps, nb_vers)
      parts = Array.new(nb_vers, 0.0)
      reps.to_a.each do |rep|
        if rep.respond_to?(:paires) && rep.paires.any?
          repartir_paires(rep.paires, parts)
        else
          repartir_egal(rep, parts)
        end
      end
      parts
    end

    # Facteur brut -> score de chaque critère : poids / (phones · écart-type · Σ poids).
    def echelles_par_vers(details, total_phones, calibration, longueur = nil)
      total_weight = details.values.sum { |d| d[:poids] }
      details.to_h do |key, d|
        ecart = calibration ? calibration.ecart_type(key, longueur) : 1.0
        ok = ecart.positive? && total_phones.positive? && total_weight.positive?
        [key, ok ? d[:poids] / (total_phones * ecart * total_weight) : 0.0]
      end
    end

    def repartir_paires(paires, parts)
      paires.each do |pair|
        parts[pair[:premiere].vers] += pair[:contribution] / 2.0
        parts[pair[:seconde].vers] += pair[:contribution] / 2.0
      end
    end

    def repartir_egal(rep, parts)
      verses = rep.respond_to?(:occurrences) ? rep.occurrences.map(&:vers) : rep.vers
      verses.each { |v| parts[v] += rep.total / verses.size }
    end
  end
end

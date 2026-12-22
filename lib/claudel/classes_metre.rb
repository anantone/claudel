# frozen_string_literal: true

module Claudel
  # Classes de mètre du vers classique (voir l'en-tête de calibration.rb,
  # « Normes par classe de mètre ») : vers courts (odes, chansons) et vers
  # longs (décasyllabe et alexandrin), selon la longueur médiane des vers du
  # poème.
  # @private
  module ClassesMetre
    # Vers longs à partir de SEUIL_VERS_LONGS syllabes de longueur médiane.
    SEUIL_VERS_LONGS = 10
    # Pas de normes par classe si une classe a moins de N_MIN poèmes.
    N_MIN = 30
    CLASSES = %i[courts longs].freeze

    module_function

    # @param longueur [Float, nil] longueur médiane des vers
    # @return [Symbol, nil] :courts, :longs ; nil sans longueur
    def classe(longueur)
      return nil unless longueur.to_f.positive?

      longueur >= SEUIL_VERS_LONGS ? :longs : :courts
    end

    # Les résultats rangés par classe ; nil si une classe a moins de N_MIN
    # poèmes. Les poèmes sans longueur n'entrent dans aucune.
    # @param results [Array<ResultatScore>]
    # @return [Hash{Symbol => Array<ResultatScore>}, nil]
    def grouper(results)
      groupes = results.group_by { |r| classe(r.longueur_vers) }.slice(*CLASSES)
      groupes if CLASSES.all? { |c| groupes.fetch(c, []).size >= N_MIN }
    end
  end
end

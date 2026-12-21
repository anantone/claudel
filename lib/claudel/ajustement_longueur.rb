# frozen_string_literal: true

module Claudel
  # Densité d'un critère rapportée à la longueur médiane des vers (voir
  # l'en-tête de calibration.rb, « Rythme et longueur des vers ») : pente de
  # la densité sur ln(longueur), moindres carrés sur un corpus, et densité
  # ajustée
  #     densité − pente · (ln longueur − log_moyen)
  # @private
  module AjustementLongueur
    # Pas d'ajustement sur un corpus de moins de N_MIN poèmes de longueur
    # connue, ou dont les longueurs varient trop peu (écart-type de leur
    # logarithme sous ECART_LOG_MIN, environ 5 %) : la pente n'y serait que
    # du bruit.
    N_MIN = 30
    ECART_LOG_MIN = 0.05

    module_function

    # @param longueurs [Array<Float, nil>] longueur médiane des vers de chaque poème
    # @param valeurs [Array<Float>] densités, dans le même ordre
    # @return [Hash, nil] { pente:, log_moyen: }, nil si le corpus ne s'y prête pas
    def ajuster(longueurs, valeurs)
      paires = longueurs.zip(valeurs).select { |l, _| l.to_f.positive? }.map { |l, v| [Math.log(l), v] }
      return nil if paires.size < N_MIN

      log_moyen = moyenne(paires.map(&:first))
      return nil if dispersion(paires, log_moyen) < ECART_LOG_MIN

      { pente: pente(paires, log_moyen), log_moyen: log_moyen }
    end

    # Densité ajustée ; telle quelle sans ajustement ou sans longueur.
    # @param ajustement [Hash, nil] { pente:, log_moyen: }
    # @param longueur [Float, nil]
    # @return [Float]
    def densite(density, ajustement, longueur)
      return density unless ajustement && longueur.to_f.positive?

      density - (ajustement[:pente] * (Math.log(longueur) - ajustement[:log_moyen]))
    end

    # Écart-type des x de paires [x, y], x de moyenne +centre+.
    def dispersion(paires, centre) = Math.sqrt(moyenne(paires.map { |x, _| (x - centre)**2 }))

    # Pente des moindres carrés de paires [x, y], x de moyenne +centre+.
    def pente(paires, centre)
      my = moyenne(paires.map(&:last))
      paires.sum { |x, y| (x - centre) * (y - my) } / paires.sum { |x, _| (x - centre)**2 }
    end

    def moyenne(valeurs) = valeurs.sum / valeurs.size.to_f

    private_class_method :dispersion, :pente, :moyenne
  end
end

# frozen_string_literal: true

module Claudel
  # Saturation d'une chaîne de paires de même forme (critère :echos) : une
  # forme qui revient de proche en proche (le préfixe « dé- » onze fois de
  # suite) devient un procédé. La k-ième paire d'une chaîne vaut ×k^(−exposant)
  # (k = 1, 2, …), exposant = réglage +saturation+ ; la chaîne se rompt quand
  # deux occurrences sont à plus de 2·+proximite_lambda+ phones.
  # @private
  module Chaines
    module_function

    # Multiplie en place la contribution de chaque paire (+details+, dans
    # l'ordre) et note son facteur dans +:saturation+.
    # @param details [Array<Hash>] paires { distance:, contribution: }
    # @param cfg [Hash] réglages du critère :echos (saturation, proximite_lambda)
    # @return [Array<Hash>] +details+
    def saturer(details, cfg)
      exposant = cfg[:saturation].to_f
      rupture = 2 * cfg[:proximite_lambda].to_f
      return details unless exposant.positive?

      rang = 0
      details.each do |pair|
        rang = pair[:distance] > rupture ? 1 : rang + 1
        pair[:saturation] = rang**-exposant
        pair[:contribution] *= pair[:saturation]
      end
      details
    end
  end
end

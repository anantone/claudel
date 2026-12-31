# frozen_string_literal: true

module Claudel
  # Chaînes de paires : les liens les plus forts entre les mots d'une même forme
  # (critères :rimes et :echos), et la saturation (critère :echos) : une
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
      return details unless exposant.positive?

      rang = 0
      details.each do |pair|
        rang = rang_suivant(rang, pair, cfg)
        pair[:saturation] = pair[:contribution].zero? ? 1.0 : rang**-exposant
        pair[:contribution] *= pair[:saturation]
      end
    end

    # Rang de +pair+ dans sa chaîne, après +rang+ paires. Une paire qui ne
    # vaut rien (deux parties d'un même verbe à pronoms) n'en prend pas.
    def rang_suivant(rang, pair, cfg)
      return rang if pair[:contribution].zero?

      pair[:distance] > 2 * cfg[:proximite_lambda].to_f ? 1 : rang + 1
    end

    # Même calcul quand les paires n'ont pas toutes le même niveau
    # (NiveauxMots) : le rang d'une paire ne compte que celles de son niveau
    # ou plus, un écho faible ne sature pas un écho plein.
    # @param details [Array<Hash>] paires { niveau:, distance:, contribution: }
    # @return [Array<Hash>]
    def saturer_par_niveau(details, cfg)
      niveaux = details.map { |p| p[:niveau] }.uniq
      return saturer(details, cfg) if niveaux.size < 2

      niveaux.flat_map { |niveau| saturees_au_niveau(niveau, details, cfg) }.sort_by { |p| bornes(p) }
    end

    # Les paires de ce niveau, saturées parmi celles qui le valent au moins.
    def saturees_au_niveau(niveau, details, cfg)
      chaine = details.select { |p| p[:niveau] >= niveau }.map(&:dup)
      saturer(chaine, cfg).select { |p| p[:niveau] == niveau }
    end

    # Les paires les plus fortes qui relient les mots sans boucle.
    # @param pairs [Array<Hash>] paires { premiere:, seconde:, contribution: }
    # @return [Array<Hash>]
    def plus_forts_liens(pairs)
      chaines = Hash.new { |h, occ| h[occ] = [occ] }.compare_by_identity
      fortes = pairs.sort_by { |p| [-p[:contribution], *bornes(p)] }
      fortes.select { |p| lien_nouveau?(chaines, p[:premiere], p[:seconde]) }.sort_by { |p| bornes(p) }
    end

    # Réunit les chaînes des deux mots ; faux s'ils sont déjà reliés.
    def lien_nouveau?(chaines, occ_a, occ_b)
      une = chaines[occ_a]
      autre = chaines[occ_b]
      return false if une.equal?(autre)

      une.concat(autre).each { |occ| chaines[occ] = une }
      true
    end

    def bornes(pair) = [pair[:premiere].debut, pair[:seconde].debut]

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :rang_suivant, :saturees_au_niveau, :lien_nouveau?, :bornes
  end
end

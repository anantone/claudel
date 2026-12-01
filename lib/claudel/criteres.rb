# frozen_string_literal: true

#
# criteres.rb — registre des critères de densité phonétique (notes §5).
#
# Chaque critère est un module enregistré ici, exposant :
#   .cle                     -> Symbol (clé de configuration ; pas .name,
#                               qui doit rester le nom du module Ruby)
#   .poids_par_defaut(regime)  -> poids par défaut (selon le régime du poème)
#   .score_brut(poem, config) -> score BRUT (non normalisé)
# Le poids effectif se règle via config[:poids_criteres][cle] : ajouter un critère
# ou modifier les pondérations ne demande AUCUN changement de code (notes §5).
#

module Claudel
  # Registre des critères (voir en-tête).
  module Criteres
    @registry = {}

    class << self
      # Enregistre un critère (module répondant à .cle / .poids_par_defaut / .score_brut).
      # @param criterion [Module]
      def enregistrer(criterion)
        @registry[criterion.cle] = criterion
      end

      # @return [Array<Module>] tous les critères enregistrés
      def tous
        @registry.values
      end

      # @param name [Symbol]
      # @return [Module, nil] le critère nommé +name+
      def [](name)
        @registry[name]
      end

      # Fusionne +config+ sur les +defaults+ d'un critère, en fusionnant aussi
      # les sous-hashes (ex. poids_unites, poids_positions) : surcharger une
      # seule clé imbriquée conserve les autres valeurs par défaut.
      # @param defaults [Hash]
      # @param config [Hash]
      # @return [Hash]
      def fusionner_reglages(defaults, config)
        defaults.merge(config) do |_key, default, value|
          default.is_a?(Hash) && value.is_a?(Hash) ? default.merge(value) : value
        end
      end
    end
  end
end

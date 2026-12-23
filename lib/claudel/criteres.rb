# frozen_string_literal: true

#
# criteres.rb — registre des critères de densité phonétique (notes §5).
#
# Chaque critère est un module enregistré ici, exposant :
#   .cle                     -> Symbol (clé de configuration ; pas .name,
#                               qui doit rester le nom du module Ruby)
#   .poids_par_defaut(regime)  -> poids par défaut (selon le régime du poème)
#   .score_brut(poem, config) -> score BRUT (non normalisé)
#   ::DEFAUTS                -> Hash de ses réglages et de leurs valeurs par
#                               défaut, {} s'il n'en a pas : sans la constante,
#                               tout score avec une config lève NameError
#   .expliquer(poem, config) -> facultatif : ses répétitions, dont les +total+
#                               font le score brut (détail et apport par vers)
# Le poids effectif se règle via config[:poids_criteres][cle] ; un critère
# s'ajoute par Criteres.enregistrer, sans toucher au code du gem (notes §5).
#

module Claudel
  # Registre des critères (voir en-tête).
  module Criteres
    @registry = {}

    # Anciennes clés de critères, encore acceptées dans les poids
    # (poids_criteres, --poids) et les statistiques d'une calibration.
    ANCIENNES_CLES = { patterns_rythmiques: :motifs_rythmiques }.freeze

    class << self
      # Enregistre un critère (module répondant au protocole de l'en-tête).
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
        @registry[cle_actuelle(name)]
      end

      # @private
      # @param name [Symbol, String] clé d'un critère, éventuellement ancienne
      # @return [Symbol, String] la clé d'aujourd'hui, du même genre
      def cle_actuelle(name)
        nouvelle = ANCIENNES_CLES[name.to_s.to_sym]
        return name unless nouvelle

        name.is_a?(String) ? nouvelle.to_s : nouvelle
      end

      # @private
      # +hash+ dont les clés de critères anciennes sont remplacées par celles
      # d'aujourd'hui (une clé d'aujourd'hui déjà présente l'emporte).
      # @param hash [Hash]
      # @return [Hash]
      def renommer_cles(hash)
        hash.each_with_object({}) do |(k, v), acc|
          nouvelle = cle_actuelle(k)
          acc[nouvelle] = v unless nouvelle != k && hash.key?(nouvelle)
        end
      end

      # Fusionne +config+ sur les +defaults+ d'un critère, en fusionnant aussi
      # les sous-hashes (ex. poids_positions, insistances) : surcharger une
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

# frozen_string_literal: true

require 'json'

#
# calibration.rb — standardisation des densités sur un corpus (notes §5).
#
# Les densités brutes des critères n'ont pas la même échelle (sur les
# échantillons : générale ≈ 0.22, positionnelle ≈ 0.03, rythme ≈ 0.06) :
# à poids égaux, la répétition générale pèse ~70 % du score. Une calibration
# retient, par critère, la moyenne et l'écart-type de la densité sur un
# corpus ; chaque densité est alors centrée-réduite avant pondération
#     z = (densité − moyenne) / écart-type
# si bien qu'un poids de 1.0 a le même sens pour tous les critères, et que le
# score se lit en écarts-types : 0 = poème moyen du corpus, > 0 = plus dense.
#
# Les densités dépendent des réglages des critères (proximite_lambda, etc.) :
# la calibration enregistre ceux utilisés (+reglages+) pour pouvoir signaler
# une calibration appliquée avec d'autres réglages.
#

module Claudel
  # Statistiques de calibration (voir en-tête).
  # - +stats+    : { critère => { moyenne:, ecart_type: } }
  # - +n+        : nombre de poèmes du corpus
  # - +reglages+ : réglages des critères au moment de la calibration
  Calibration = Struct.new(:stats, :n, :reglages, keyword_init: true)

  class Calibration
    # Clés de config qui ne changent pas les densités (exclues de +reglages+).
    CLES_NEUTRES = %i[poids_criteres calibration].freeze

    # Calibration de référence livrée avec le gem : poésie contemporaine,
    # 4 428 poèmes de 1 412 auteurs parus de 2012 à 2026 dans trois revues en
    # ligne. Les z se lisent par rapport à cette norme (un poème rimé
    # classique ressort positif) — voir data/README.md.
    CHEMIN_REFERENCE = File.expand_path('../../data/calibration.json', __dir__)

    class << self
      # @return [Calibration] la calibration de référence (CHEMIN_REFERENCE)
      def reference = charger(CHEMIN_REFERENCE)

      # Calibre sur un corpus déjà scoré (scores non calibrés). Les poèmes
      # sans phones (fichier vide…) sont ignorés : leurs densités nulles
      # fausseraient moyenne et écart-type.
      # @param results [Array<ResultatScore>]
      # @param config [Hash] réglages utilisés pour scorer +results+
      # @return [Calibration]
      # @raise [ArgumentError] si aucun poème non vide
      def ajuster(results, config: {})
        results = results.select { |r| r.total_phones.positive? }
        raise ArgumentError, 'calibration : corpus vide' if results.empty?

        new(stats: stats_densite(results), n: results.size, reglages: reglages_de(config))
      end

      # @return [Hash{Symbol => Hash}] { critère => { moyenne:, ecart_type: } }
      def stats_densite(results)
        results.first.criteres.keys.to_h do |key|
          values = results.map { |r| r.criteres[key][:densite] }
          [key, { moyenne: moyenne(values), ecart_type: ecart_type(values) }]
        end
      end

      # @param path [String] fichier JSON écrit par #save
      # @return [Calibration]
      def charger(path)
        data = JSON.parse(File.read(path), symbolize_names: true)
        new(stats: data.fetch(:stats), n: data.fetch(:n), reglages: data.fetch(:reglages, {}))
      rescue KeyError, JSON::ParserError => e
        raise ArgumentError, "calibration invalide (#{path}) : #{e.message}"
      end

      # Réglages EFFECTIFS des critères (DEFAUTS de chaque critère + +config+),
      # ceux qui influent sur les densités : un défaut modifié dans le code
      # (ex. lambda_rime) rend donc une ancienne calibration incompatible.
      # Sous forme JSON (symboles -> chaînes) : comparables avant et après
      # #save/#load.
      # @return [Hash]
      def reglages_de(config)
        defaults = Criteres.tous.reduce({}) { |acc, c| Criteres.fusionner_reglages(acc, c::DEFAUTS) }
        effective = Criteres.fusionner_reglages(defaults, config.except(*CLES_NEUTRES))
        JSON.parse(JSON.generate(effective), symbolize_names: true)
      end

      def moyenne(values) = values.sum / values.size.to_f

      # Écart-type de population (le corpus est la référence, pas un échantillon).
      def ecart_type(values)
        avg = moyenne(values)
        Math.sqrt(values.sum { |v| (v - avg)**2 } / values.size)
      end
    end

    # Densité centrée-réduite ; 0.0 si le critère est constant sur le corpus.
    # @param key [Symbol] critère
    # @param density [Float]
    # @return [Float]
    # @raise [ArgumentError] si le critère est absent de la calibration
    def centrer_reduire(key, density)
      stat = stats[key] or raise ArgumentError, "calibration : critère #{key} absent"
      stat[:ecart_type].positive? ? (density - stat[:moyenne]) / stat[:ecart_type] : 0.0
    end

    # @return [Boolean] +config+ a les mêmes réglages de critères que la calibration
    def correspond?(config)
      Calibration.reglages_de(config) == reglages
    end

    # @param path [String]
    def sauvegarder(path)
      File.write(path, "#{JSON.pretty_generate(to_h)}\n")
    end
  end
end

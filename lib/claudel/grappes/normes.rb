# frozen_string_literal: true

module Claudel
  module Grappes
    # Normes de fréquence des sons par position, et loi nulle des fenêtres
    # (data/normes_sons.json, régénéré par `rake calibrations` via
    # script/normes_sons.rb).
    module Normes
      CHEMIN = File.expand_path('../../../data/normes_sons.json', __dir__)
      # Longueurs de fenêtre (en syllabes) de la loi nulle.
      LONGUEURS = (3..40)
      # Probabilité d'un son absent de la norme.
      PROBA_RARE = 0.002

      class << self
        # Normes chargées une fois par (fichier, t_min) ; loi nulle recalculée
        # si le fichier a été calculé pour un autre +t_min+.
        # @return [Hash] { voyelle: {son => p}, consonne: {…}, null: {L => [moy, sd]} }
        def charger(cfg)
          path = cfg[:normes] || CHEMIN
          @cache ||= {}
          @cache[[path, cfg[:t_min]]] ||= analyser(JSON.parse(File.read(path)), cfg[:t_min])
        end

        # Normes d'un ensemble de corpus : pour chaque corpus, la part des
        # syllabes portant chaque son à chaque position ; moyenne des corpus
        # à poids égaux (corpus mixte, à l'image des calibrations).
        # @param corpora [Array<Array<Array<Scansion::Accents::Analyse>>>]
        # @return [Hash] prêt pour JSON (avec la loi nulle pour +t_min+)
        def construire(corpora, t_min:)
          normes = frequences(corpora)
          null = table_nulle(normes, t_min).transform_values { |ms| ms.map { |x| x.round(4) } }
          normes.merge(t_min: t_min, null: null)
        end

        # Loi nulle : moyenne et écart-type de (meilleure grappe de voyelle +
        # meilleure grappe de consonne) sur +draws+ fenêtres de L syllabes
        # tirées selon les normes (tirage reproductible).
        # @return [Hash{Integer => Array(Float, Float)}]
        def table_nulle(normes, t_min, draws: 400)
          rng = Random.new(20_261_128)
          LONGUEURS.to_h do |len|
            [len, moyenne_ecart_type(Array.new(draws) { score_fenetre_aleatoire(normes, len, t_min, rng) })]
          end
        end

        private

        def analyser(data, t_min)
          normes = { voyelle: data.fetch('voyelle'), consonne: data.fetch('consonne') }
          null = data['null'] if data['t_min'] == t_min
          normes.merge(null: null ? null.to_h { |len, ms| [len.to_i, ms] } : table_nulle(normes, t_min))
        end

        def frequences(corpora)
          freqs = EMPLACEMENTS.keys.to_h { |slot| [slot, Hash.new(0.0)] }
          corpora.each do |poems|
            ajouter_corpus(freqs, poems.flat_map do |poem|
              Grappes.emplacements(poem)
            end, corpora.size)
          end
          freqs.transform_values { |h| h.sort_by { |_, p| -p }.to_h { |snd, p| [snd, p.round(6)] } }
        end

        def ajouter_corpus(freqs, emplacements, n_corpora)
          EMPLACEMENTS.each do |slot, field|
            emplacements.filter_map(&field).tally.each do |snd, n|
              freqs[slot][snd] += n.to_f / emplacements.size / n_corpora
            end
          end
        end

        def score_fenetre_aleatoire(normes, len, t_min, rng)
          EMPLACEMENTS.keys.sum do |slot|
            seq = Array.new(len) { tirer(normes[slot], rng) }
            prob = ->(snd) { normes[slot].fetch(snd, PROBA_RARE) }
            Statistiques.meilleure_par_son(seq, prob, t_min).map { |c| c[:s] }.max || 0.0
          end
        end

        # Tire un son selon une table de fréquences (le reste : pas de son).
        def tirer(table, rng)
          r = rng.rand
          table.each do |snd, p|
            return snd if r < p

            r -= p
          end
          nil
        end

        def moyenne_ecart_type(values)
          mean = values.sum / values.size
          [mean, Math.sqrt(values.sum { |x| (x - mean)**2 } / values.size)]
        end
      end
    end
  end
end

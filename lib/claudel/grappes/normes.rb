# frozen_string_literal: true

module Claudel
  module Grappes
    # Normes de fréquence des sons par position, et loi nulle des fenêtres
    # (data/normes_sons.json, régénéré par `rake calibrations` via
    # script/normes_sons.rb).
    module Normes
      PATH = File.expand_path('../../../data/normes_sons.json', __dir__)
      # Longueurs de fenêtre (en syllabes) de la loi nulle.
      LENGTHS = (3..40)
      # Probabilité d'un son absent de la norme.
      RARE = 0.002

      class << self
        # Normes chargées une fois par (fichier, t_min) ; loi nulle recalculée
        # si le fichier a été calculé pour un autre +t_min+.
        # @return [Hash] { voyelle: {son => p}, consonne: {…}, null: {L => [moy, sd]} }
        def load(cfg)
          path = cfg[:norms] || PATH
          @cache ||= {}
          @cache[[path, cfg[:t_min]]] ||= parse(JSON.parse(File.read(path)), cfg[:t_min])
        end

        # Normes d'un ensemble de corpus : pour chaque corpus, la part des
        # syllabes portant chaque son à chaque position ; moyenne des corpus
        # à poids égaux (corpus mixte, à l'image des calibrations).
        # @param corpora [Array<Array<Array<Scansion::Accents::Analysis>>>]
        # @return [Hash] prêt pour JSON (avec la loi nulle pour +t_min+)
        def build(corpora, t_min:)
          norms = frequencies(corpora)
          null = null_table(norms, t_min).transform_values { |ms| ms.map { |x| x.round(4) } }
          norms.merge(t_min: t_min, null: null)
        end

        # Loi nulle : moyenne et écart-type de (meilleure grappe de voyelle +
        # meilleure grappe de consonne) sur +draws+ fenêtres de L syllabes
        # tirées selon les normes (tirage reproductible).
        # @return [Hash{Integer => Array(Float, Float)}]
        def null_table(norms, t_min, draws: 400)
          rng = Random.new(20_261_128)
          LENGTHS.to_h do |len|
            [len, mean_sd(Array.new(draws) { random_window_score(norms, len, t_min, rng) })]
          end
        end

        private

        def parse(data, t_min)
          norms = { voyelle: data.fetch('voyelle'), consonne: data.fetch('consonne') }
          null = data['null'] if data['t_min'] == t_min
          norms.merge(null: null ? null.to_h { |len, ms| [len.to_i, ms] } : null_table(norms, t_min))
        end

        def frequencies(corpora)
          freqs = SLOTS.keys.to_h { |slot| [slot, Hash.new(0.0)] }
          corpora.each { |poems| add_corpus(freqs, poems.flat_map { |poem| Grappes.slots(poem) }, corpora.size) }
          freqs.transform_values { |h| h.sort_by { |_, p| -p }.to_h { |snd, p| [snd, p.round(6)] } }
        end

        def add_corpus(freqs, slots, n_corpora)
          SLOTS.each do |slot, field|
            slots.filter_map(&field).tally.each { |snd, n| freqs[slot][snd] += n.to_f / slots.size / n_corpora }
          end
        end

        def random_window_score(norms, len, t_min, rng)
          SLOTS.keys.sum do |slot|
            seq = Array.new(len) { draw(norms[slot], rng) }
            prob = ->(snd) { norms[slot].fetch(snd, RARE) }
            Statistiques.best_by_sound(seq, prob, t_min).map { |c| c[:s] }.max || 0.0
          end
        end

        # Tire un son selon une table de fréquences (le reste : pas de son).
        def draw(table, rng)
          r = rng.rand
          table.each do |snd, p|
            return snd if r < p

            r -= p
          end
          nil
        end

        def mean_sd(values)
          mean = values.sum / values.size
          [mean, Math.sqrt(values.sum { |x| (x - mean)**2 } / values.size)]
        end
      end
    end
  end
end

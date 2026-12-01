# frozen_string_literal: true

module Claudel
  module Insistance
    # Normes de fréquence des sons par position, et loi nulle des fenêtres
    # (data/normes_sons.json, fait par script/normes_sons.rb).
    module Normes
      CHEMIN = File.expand_path('../../../data/normes_sons.json', __dir__)
      # Longueurs de fenêtre (en syllabes) de la loi nulle.
      LONGUEURS = (3..40)
      # Probabilité d'un son absent de la norme.
      PROBA_RARE = 0.002

      class << self
        # Normes chargées une fois par (fichier, t_min) ; loi nulle recalculée
        # si le fichier a été calculé pour un autre +t_min+.
        # @return [Hash] `{ voyelle: { son => p }, consonne: { … }, null: { L => [moy, sd] } }`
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
          construire_depuis_comptes(corpora.map { |poems| poems.map { |poem| comptes(poem) } }, t_min: t_min)
        end

        # Comme +construire+, à partir des comptes de chaque poème (+comptes+) :
        # ce que renvoient les processus de script/normes_sons.rb, plus léger
        # que les analyses.
        # @param corpora [Array<Array<Hash>>] par corpus, les comptes de ses poèmes
        def construire_depuis_comptes(corpora, t_min:)
          normes = frequences(corpora)
          null = table_nulle(normes, t_min).transform_values { |ms| ms.map { |x| x.round(4) } }
          normes.merge(t_min: t_min, null: null)
        end

        # Comptes des sons d'un poème : { voyelle: { son => n }, consonne: { … },
        # positions: nombre de positions (syllabes hors e caducs) }.
        # @param poem [Array<Scansion::Accents::Analyse>]
        # @return [Hash]
        def comptes(poem)
          emplacements = Insistance.emplacements(poem)
          EMPLACEMENTS.to_h { |slot, field| [slot, emplacements.filter_map(&field).tally] }
                      .merge(positions: emplacements.size)
        end

        # Loi nulle : moyenne et écart-type de (meilleure insistance de voyelle +
        # meilleure insistance de consonne) sur +draws+ fenêtres de L syllabes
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

        # Fréquences moyennes des corpus à poids égaux ; dans un corpus, la part
        # des positions de tout le corpus (et non la moyenne des poèmes).
        def frequences(corpora)
          freqs = EMPLACEMENTS.keys.to_h { |slot| [slot, Hash.new(0.0)] }
          corpora.each { |comptes| ajouter_corpus(freqs, comptes, corpora.size) }
          freqs.transform_values { |h| h.sort_by { |_, p| -p }.to_h { |snd, p| [snd, p.round(6)] } }
        end

        def ajouter_corpus(freqs, comptes, n_corpora)
          positions = comptes.sum { |c| c[:positions] }
          EMPLACEMENTS.each_key do |slot|
            somme(comptes, slot).each { |snd, n| freqs[slot][snd] += n.to_f / positions / n_corpora }
          end
        end

        # Comptes d'une position additionnés sur les poèmes (ordre de première
        # apparition, comme un tally du corpus entier).
        def somme(comptes, slot)
          comptes.each_with_object(Hash.new(0)) { |c, acc| c[slot].each { |snd, n| acc[snd] += n } }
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

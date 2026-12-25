# frozen_string_literal: true

module Claudel
  module Insistance
    # Normes de fréquence des sons par position, et loi nulle des fenêtres
    # (data/normes_sons.json, fait par script/normes_sons.rb).
    module Normes
      CHEMIN = File.expand_path('../../../data/normes_sons.json', __dir__)
      # Longueurs de fenêtre (en syllabes) de la loi nulle.
      LONGUEURS = (3..40)
      # Fenêtres tirées par longueur pour la loi nulle. Avec 400, ses moyennes
      # portaient un bruit de 3 % (0,08 sur 2,6 à 12 syllabes), retiré au sort
      # à chaque changement des normes, si petit soit-il : le critère bougeait
      # d'autant sans que rien ait changé. Avec 4 000, 1 % ; une table prend
      # alors 36 s (4 s avant), à la fabrication des normes ou au chargement
      # pour d'autres réglages que ceux du fichier.
      TIRAGES = 4000
      # Probabilité d'un son absent de la norme.
      PROBA_RARE = 0.002

      class << self
        # Normes chargées une fois par (fichier, réglages) ; loi nulle
        # recalculée si le fichier a été calculé pour d'autres réglages
        # (+t_min+, +entrelacs+).
        # @return [Hash] `{ voyelle: { son => p }, consonne: { … }, null: { L => loi } }`,
        #   loi = `{ paire: [moy, sd], voyelle: [moy, sd], consonne: [moy, sd] }`
        # @private
        def charger(cfg)
          path = cfg[:normes] || CHEMIN
          reglages = reglages_de(cfg)
          @cache ||= {}
          # lu en UTF-8 quelle que soit la locale : les sons sont en API
          @cache[[path, reglages]] ||= analyser(JSON.parse(File.read(path, encoding: Encoding::UTF_8)), reglages)
        end

        # Réglages dont dépend la loi nulle.
        def reglages_de(cfg) = { t_min: cfg[:t_min], entrelacs: cfg[:entrelacs] }

        # Normes d'un ensemble de corpus : pour chaque corpus, la part des
        # syllabes portant chaque son à chaque position ; moyenne des corpus
        # à poids égaux (corpus mixte, à l'image des calibrations).
        # @param corpora [Array<Array<Array<Scansion::Accents::Analyse>>>]
        # @param reglages [Hash] { t_min:, entrelacs: } (reglages_de)
        # @param tirages [Integer] fenêtres tirées par longueur pour la loi nulle
        # @return [Hash] prêt pour JSON (avec la loi nulle pour ces réglages)
        # @private
        def construire(corpora, reglages, tirages: TIRAGES)
          par_poeme = corpora.map { |poems| poems.map { |poem| comptes(poem) } }
          construire_depuis_comptes(par_poeme, reglages, tirages: tirages)
        end

        # Comme +construire+, à partir des comptes de chaque poème (+comptes+) :
        # ce que renvoient les processus de script/normes_sons.rb, plus léger
        # que les analyses.
        # @param corpora [Array<Array<Hash>>] par corpus, les comptes de ses poèmes
        def construire_depuis_comptes(corpora, reglages, tirages: TIRAGES)
          normes = frequences(corpora)
          null = table_nulle(normes, reglages, tirages: tirages).transform_values do |loi|
            loi.transform_values { |ms| ms.map { |x| x.round(4) } }
          end
          normes.merge(reglages).merge(null: null)
        end

        # Comptes des sons d'un poème : { voyelle: { son => n }, consonne: { … },
        # positions: { voyelle: n, consonne: n } } (nombre de positions de
        # chacune : les e caducs ne comptent que pour la consonne).
        # @param poem [Array<Scansion::Accents::Analyse>]
        # @return [Hash]
        def comptes(poem)
          emplacements = Insistance.emplacements(poem)
          EMPLACEMENTS.to_h { |slot| [slot, emplacements.flat_map { |e| Insistance.sons_de(e, slot) }.tally] }
                      .merge(positions: EMPLACEMENTS.to_h { |slot| [slot, nombre_positions(emplacements, slot)] })
        end

        # Nombre de positions de +slot+ parmi +emplacements+.
        def nombre_positions(emplacements, slot) = emplacements.count { |e| Insistance.position?(e, slot) }

        # Loi nulle : sur +tirages+ fenêtres de L syllabes tirées selon les
        # normes (tirage reproductible), moyenne et écart-type de la meilleure
        # insistance de voyelle, de la meilleure de consonne, et de leur somme
        # (+paire+).
        # @return [Hash{Integer => Hash{Symbol => Array(Float, Float)}}]
        # @private
        def table_nulle(normes, reglages, tirages: TIRAGES)
          rng = Random.new(20_261_128)
          LONGUEURS.to_h do |len|
            tires = Array.new(tirages) { meilleures_aleatoires(normes, len, reglages, rng) }
            loi = EMPLACEMENTS.to_h { |slot| [slot, moyenne_ecart_type(tires.map { |t| t[slot] })] }
            [len, loi.merge(paire: moyenne_ecart_type(tires.map { |t| t.values.sum }))]
          end
        end

        private

        def analyser(data, reglages)
          normes = { voyelle: data.fetch('voyelle'), consonne: data.fetch('consonne') }
          null = data['null'] if reglages.all? { |k, v| data[k.to_s] == v } && data['null']&.values&.first.is_a?(Hash)
          normes.merge(null: null ? lire_nulle(null) : table_nulle(normes, reglages))
        end

        def lire_nulle(null) = null.to_h { |len, loi| [len.to_i, loi.transform_keys(&:to_sym)] }

        # Fréquences moyennes des corpus à poids égaux ; dans un corpus, la part
        # des positions de tout le corpus (et non la moyenne des poèmes).
        def frequences(corpora)
          freqs = EMPLACEMENTS.to_h { |slot| [slot, Hash.new(0.0)] }
          corpora.each { |comptes| ajouter_corpus(freqs, comptes, corpora.size) }
          freqs.transform_values { |h| h.sort_by { |_, p| -p }.to_h { |snd, p| [snd, p.round(6)] } }
        end

        def ajouter_corpus(freqs, comptes, n_corpora)
          EMPLACEMENTS.each do |slot|
            positions = comptes.sum { |c| c[:positions].fetch(slot) }
            somme(comptes, slot).each { |snd, n| freqs[slot][snd] += n.to_f / positions / n_corpora }
          end
        end

        # Comptes d'une position additionnés sur les poèmes (ordre de première
        # apparition, comme un tally du corpus entier).
        def somme(comptes, slot)
          comptes.each_with_object(Hash.new(0)) { |c, acc| c[slot].each { |snd, n| acc[snd] += n } }
        end

        # { voyelle: s, consonne: s } : meilleure insistance de chaque position
        # d'une fenêtre tirée au hasard (0 si aucune).
        def meilleures_aleatoires(normes, len, reglages, rng)
          EMPLACEMENTS.to_h do |slot|
            seq = Array.new(len) { tirer_position(normes[slot], slot, rng) }
            prob = ->(snd) { normes[slot].fetch(snd, PROBA_RARE) }
            cands = Statistiques.meilleure_par_son(seq, prob, reglages[:t_min], reglages[:entrelacs])
            [slot, cands.map { |c| c[:s] }.max || 0.0]
          end
        end

        # Sons d'une position tirée au hasard : une voyelle au plus, des consonnes.
        def tirer_position(table, slot, rng)
          slot == :voyelle ? [tirer(table, rng)].compact : tirer_ensemble(table, rng)
        end

        # Consonnes d'une syllabe tirée au hasard : chacune avec sa probabilité
        # (part des syllabes qui la contiennent).
        def tirer_ensemble(table, rng) = table.filter_map { |snd, p| snd if rng.rand < p }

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

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :nombre_positions
    end
  end
end

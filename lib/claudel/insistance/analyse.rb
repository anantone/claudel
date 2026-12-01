# frozen_string_literal: true

module Claudel
  module Insistance
    # Insistances d'un poème (voir insistance.rb, étapes 2 à 5).
    class Analyse
      # @param emplacements [Array<Emplacement>] positions du poème
      # @param cfg [Hash] réglages (Criteres::Insistances::DEFAUTS[:insistances])
      # @param facteur_mot [#call] (mot1, mot2) -> 1.0 ou pénalité de mot
      def initialize(emplacements, cfg, facteur_mot)
        @emplacements = emplacements
        @cfg = cfg
        @word_factor = facteur_mot
        @normes = Normes.charger(cfg)
      end

      # @return [Array<Cas>] insistances de total > 0, par total décroissant
      def insistances
        return [] if @emplacements.size < 3

        kept = EMPLACEMENTS.keys.flat_map { |slot| Selection.glouton(candidats(slot)) }
        peser(kept)
        score_fenetres(kept)
        kept.select { |c| c[:total].positive? }.sort_by { |c| -c[:total] }.map { |c| en_insistance(c) }
      end

      private

      # Poids relatif de chaque insistance (moyenne de ses occurrences / poids
      # moyen d'une syllabe du poème).
      def peser(kept)
        mean_w = @emplacements.sum { |s| poids_occurrence(s) } / @emplacements.size
        kept.each { |c| c[:poids] = poids_insistance(c) / mean_w }
      end

      # Indices des positions de chaque fenêtre (une par vers, dans l'ordre).
      def fenetres
        @fenetres ||= vers_tries.map { |v| fenetre(v) }
      end

      def par_vers = @par_vers ||= @emplacements.each_index.group_by { |i| @emplacements[i].vers }

      def vers_tries = par_vers.keys.sort

      def fenetre(verse)
        own = par_vers[verse]
        spill = debord(own.size)
        voisin(verse - 1).last(spill) + own + voisin(verse + 1).first(spill)
      end

      # Syllabes prises à chaque voisin : debord, plus pour atteindre fenetre_min.
      def debord(taille) = [@cfg[:debord], ((@cfg[:fenetre_min] - taille) / 2.0).ceil].max

      def voisin(verse) = par_vers.fetch(verse, [])

      # Part de la fenêtre +indice+ : min(1, syllabes propres / pas_min). Une
      # fenêtre par vers : des vers de 2 syllabes ouvraient chacun une fenêtre
      # élargie à leurs voisins, et le même passage comptait plusieurs fois
      # (« Que lire ? / Quelle ire ? / Qui leurre ? » : z +14, contre +4 pour
      # le même texte en un vers). Avec cette part, pas_min syllables pèsent
      # une fenêtre, quelle que soit leur coupe en vers.
      def part(indice)
        min = @cfg.fetch(:pas_min, 0).to_f
        min.positive? ? [par_vers[vers_tries[indice]].size / min, 1.0].min : 1.0
      end

      # Insistances candidates d'une position dans toutes les fenêtres.
      def candidats(slot)
        field = EMPLACEMENTS[slot]
        prob = attendu(slot, field)
        fenetres.each_with_index.flat_map do |w, wi|
          Statistiques.meilleure_par_son(w.map { |i| @emplacements[i][field] }, prob, @cfg[:t_min])
                      .map { |c| localiser(c, slot, w, wi).merge(p: prob.call(c[:snd])) }
        end
      end

      # Candidate d'une fenêtre, rapportée aux indices du poème.
      def localiser(cand, slot, fenetre, window_idx)
        rel = cand[:rel]
        cand.merge(emplacement: slot, fenetre: window_idx, idx: rel.map do |r|
          fenetre[r]
        end, etendue: rel.last - rel.first + 1)
      end

      # p = (compte dans le poème + α·p_norme) / (syllabes + α)
      def attendu(slot, field)
        counts = @emplacements.filter_map(&field).tally
        alpha = @cfg[:alpha]
        ->(snd) { (counts[snd] + (alpha * @normes[slot].fetch(snd, Normes::PROBA_RARE))) / (@emplacements.size + alpha) }
      end

      def poids_occurrence(slot)
        1.0 + (slot.accent ? @cfg[:poids_accent] : 0.0) + (slot.initiale ? @cfg[:poids_initiale] : 0.0)
      end

      # Poids moyen des occurrences ; une occurrence dont le mot répète un
      # mot précédent de l'insistance est pénalisée.
      def poids_insistance(cand)
        seen = []
        weights = cand[:idx].map do |i|
          slot = @emplacements[i]
          penalty = seen.map { |w| @word_factor.call(w, slot.mot) }.min || 1.0
          seen << slot.mot
          poids_occurrence(slot) * penalty
        end
        weights.sum / weights.size
      end

      # Par fenêtre : meilleure insistance de voyelle + meilleure de consonne,
      # moins la loi nulle ; l'excédent va aux deux insistances au prorata.
      def score_fenetres(kept)
        kept.each { |c| c[:total] = 0.0 }
        kept.group_by { |c| c[:fenetre] }.each do |wi, cands|
          best = EMPLACEMENTS.keys.filter_map { |slot| meilleure_de(cands, slot) }
          repartir(best, best.sum { |c| pondere(c) }, longueur(wi, best), part(wi))
        end
      end

      # Longueur de la fenêtre pour la loi nulle : plus longue si une insistance
      # fondue (Selection.fusionner) la dépasse.
      def longueur(indice, best) = [fenetres[indice].size, *best.map { |c| c[:etendue] }].max

      def meilleure_de(cands, slot) = cands.select { |c| c[:emplacement] == slot }.max_by { |c| pondere(c) }

      def pondere(cand) = cand[:s] * cand[:poids]

      def repartir(best, sum, length, share)
        mean, sd = @normes[:null].fetch(length.clamp(Normes::LONGUEURS.min, Normes::LONGUEURS.max))
        excess = sum - mean - (@cfg[:z0] * sd)
        best.each { |c| c[:total] = share * excess * pondere(c) / sum } if excess.positive?
      end

      def en_insistance(cand)
        Cas.new(emplacement: cand[:emplacement], forme: cand[:snd], occurrences: unites_de(cand),
                etendue: cand[:etendue], surprise: cand[:s], poids: cand[:poids], fenetre: cand[:fenetre],
                total: cand[:total])
      end

      # Occurrences d'une insistance (Unite :phone, position absolue du phone).
      def unites_de(cand)
        field = EMPLACEMENTS[cand[:emplacement]]
        start = field == :v ? :debut_v : :debut_c
        cand[:idx].map do |i|
          s = @emplacements[i]
          Unite.new(type: :phone, forme: s[field], vers: s.vers, debut: s[start], fin: s[start], mot: s.mot)
        end
      end
    end
  end
end

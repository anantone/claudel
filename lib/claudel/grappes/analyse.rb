# frozen_string_literal: true

module Claudel
  module Grappes
    # Grappes d'un poème (voir grappes.rb, étapes 2 à 5).
    class Analyse
      # @param slots [Array<Slot>] positions du poème
      # @param cfg [Hash] réglages (RepetitionGenerale::DEFAULTS[:grappes])
      # @param word_factor [#call] (mot1, mot2) -> 1.0 ou pénalité de mot
      def initialize(slots, cfg, word_factor)
        @slots = slots
        @cfg = cfg
        @word_factor = word_factor
        @norms = Normes.load(cfg)
      end

      # @return [Array<Grappe>] grappes de total > 0, par total décroissant
      def grappes
        return [] if @slots.size < 3

        kept = SLOTS.keys.flat_map { |slot| greedy(candidates(slot)) }
        weigh(kept)
        score_windows(kept)
        kept.select { |c| c[:total].positive? }.sort_by { |c| -c[:total] }.map { |c| to_grappe(c) }
      end

      private

      # Poids relatif de chaque grappe (moyenne de ses occurrences / poids
      # moyen d'une syllabe du poème).
      def weigh(kept)
        mean_w = @slots.sum { |s| occurrence_weight(s) } / @slots.size
        kept.each { |c| c[:weight] = cluster_weight(c) / mean_w }
      end

      # Indices des positions de chaque fenêtre (une par vers, dans l'ordre).
      def windows
        @windows ||= begin
          by_verse = @slots.each_index.group_by { |i| @slots[i].verse }
          by_verse.keys.sort.map { |v| window(by_verse, v) }
        end
      end

      def window(by_verse, verse)
        own = by_verse[verse]
        spill = [@cfg[:spill], ((@cfg[:window_min] - own.size) / 2.0).ceil].max
        by_verse.fetch(verse - 1, []).last(spill) + own + by_verse.fetch(verse + 1, []).first(spill)
      end

      # Grappes candidates d'une position dans toutes les fenêtres.
      def candidates(slot)
        field = SLOTS[slot]
        prob = expected(slot, field)
        windows.each_with_index.flat_map do |w, wi|
          Statistiques.best_by_sound(w.map { |i| @slots[i][field] }, prob, @cfg[:t_min])
                      .map { |c| locate(c, slot, w, wi) }
        end
      end

      # Candidate d'une fenêtre, rapportée aux indices du poème.
      def locate(cand, slot, window, window_idx)
        rel = cand[:rel]
        cand.merge(slot: slot, window: window_idx, idx: rel.map { |r| window[r] }, span: rel.last - rel.first + 1)
      end

      # p = (compte dans le poème + α·p_norme) / (syllabes + α)
      def expected(slot, field)
        counts = @slots.filter_map(&field).tally
        alpha = @cfg[:alpha]
        ->(snd) { (counts[snd] + (alpha * @norms[slot].fetch(snd, Normes::RARE))) / (@slots.size + alpha) }
      end

      # Par surprise décroissante, sans chevauchement pour un même son.
      def greedy(cands)
        taken = Hash.new { |h, k| h[k] = [] }
        cands.sort_by { |c| [-c[:s], c[:window]] }.select { |c| take(taken[c[:snd]], c[:idx]) }
      end

      # Prend +idx+ s'il ne chevauche aucune grappe déjà prise pour ce son.
      def take(taken, idx)
        return false if taken.any? { |other| other.intersect?(idx) }

        taken << idx
      end

      def occurrence_weight(slot)
        1.0 + (slot.stress ? @cfg[:stress_weight] : 0.0) + (slot.initial ? @cfg[:initial_weight] : 0.0)
      end

      # Poids moyen des occurrences ; une occurrence dont le mot répète un
      # mot précédent de la grappe est pénalisée.
      def cluster_weight(cand)
        seen = []
        weights = cand[:idx].map do |i|
          slot = @slots[i]
          penalty = seen.map { |w| @word_factor.call(w, slot.word) }.min || 1.0
          seen << slot.word
          occurrence_weight(slot) * penalty
        end
        weights.sum / weights.size
      end

      # Par fenêtre : meilleure grappe de voyelle + meilleure de consonne,
      # moins la loi nulle ; l'excédent va aux deux grappes au prorata.
      def score_windows(kept)
        kept.each { |c| c[:total] = 0.0 }
        kept.group_by { |c| c[:window] }.each do |wi, cands|
          best = SLOTS.keys.filter_map { |slot| best_of(cands, slot) }
          share(best, best.sum { |c| weighted(c) }, windows[wi].size)
        end
      end

      def best_of(cands, slot) = cands.select { |c| c[:slot] == slot }.max_by { |c| weighted(c) }

      def weighted(cand) = cand[:s] * cand[:weight]

      def share(best, sum, length)
        mean, sd = @norms[:null].fetch(length.clamp(Normes::LENGTHS.min, Normes::LENGTHS.max))
        excess = sum - mean - (@cfg[:z0] * sd)
        best.each { |c| c[:total] = excess * weighted(c) / sum } if excess.positive?
      end

      def to_grappe(cand)
        Grappe.new(slot: cand[:slot], form: cand[:snd], occurrences: units_of(cand), span: cand[:span],
                   surprise: cand[:s], weight: cand[:weight], window: cand[:window], total: cand[:total])
      end

      # Occurrences d'une grappe (Unit :phone, position absolue du phone).
      def units_of(cand)
        field = SLOTS[cand[:slot]]
        start = field == :v ? :v_start : :c_start
        cand[:idx].map do |i|
          s = @slots[i]
          Unit.new(type: :phone, form: s[field], verse: s.verse, start: s[start], stop: s[start], word: s.word)
        end
      end
    end
  end
end

# frozen_string_literal: true

module Claudel
  module Insistance
    # Surprise binomiale d'une suite d'occurrences (voir insistance.rb, 3).
    module Statistiques
      module_function

      # Pour chaque son présent 3 fois au moins dans +seq+ : la suite
      # d'occurrences la plus surprenante, si elle atteint +t_min+.
      # @param seq [Array<String, nil>] un son par syllabe (nil : aucun)
      # @param prob [#call] son -> probabilité attendue à une position
      # @return [Array<Hash>] { snd:, s:, rel: [rangs dans seq] }
      def meilleure_par_son(seq, prob, t_min)
        seq.each_index.group_by { |i| seq[i] }.filter_map do |snd, pos|
          next if snd.nil? || pos.size < 3

          score, first, last = meilleure_serie(pos, prob.call(snd))
          { snd: snd, s: score, rel: pos[first..last] } if score >= t_min
        end
      end

      # Meilleure suite [surprise, premier, dernier] parmi les rangs +pos+
      # (au moins 3 occurrences dans la suite).
      def meilleure_serie(pos, prob)
        best = [-1.0, 0, 2]
        (0...pos.size).each do |first|
          ((first + 2)...pos.size).each do |last|
            score = surprise(pos[last] - pos[first] + 1, last - first + 1, prob)
            best = [score, first, last] if score > best[0]
          end
        end
        best
      end

      # −log10 P(X >= hits), X ~ Binomiale(trials, prob) (mémoïsé).
      def surprise(trials, hits, prob)
        @surprise ||= {}
        @surprise[[trials, hits, prob]] ||= begin
          tail = (hits..trials).sum do |j|
            Math.exp(log_combinaisons(trials, j) + (j * Math.log(prob)) + ((trials - j) * Math.log(1 - prob)))
          end
          -Math.log10([tail, 1e-300].max)
        end
      end

      # log C(total, chosen)
      def log_combinaisons(total, chosen)
        Math.lgamma(total + 1)[0] - Math.lgamma(chosen + 1)[0] - Math.lgamma(total - chosen + 1)[0]
      end
    end
  end
end

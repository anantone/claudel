# frozen_string_literal: true

module Claudel
  module Insistance
    # Surprise binomiale d'une suite d'occurrences (voir insistance.rb, 3).
    # @private
    module Statistiques
      # Passes au plus pour stabiliser les suites entrelacées (meilleure_par_son).
      PASSES = 4
      # Surprises gardées en mémoire (.surprise) ; au-delà, tout est oublié :
      # un processus qui dure (un serveur) ne grossit pas sans fin.
      MEMO_MAX = 200_000

      module_function

      # Pour chaque son présent 3 fois au moins dans +seq+ : la suite
      # d'occurrences la plus surprenante, si elle atteint +t_min+.
      # Deux suites entrelacées ne se diluent pas : les occurrences d'une
      # autre suite d'au moins +entrelacs+ ne comptent pas comme essais (« les
      # alouettes lestes … l'ombre », /l/ et /t/ alternés : les /t/ ne
      # manquent pas au /l/). Une suite pouvant en faire passer une autre, on
      # recommence jusqu'à ce que les suites ne changent plus. Le seuil
      # +entrelacs+ écarte les suites faibles, que le hasard fait partout.
      # @param seq [Array<Array<String>, String, nil>] les sons de chaque
      #   syllabe (une syllabe peut en avoir plusieurs : ses consonnes)
      # @param prob [#call] son -> probabilité attendue à une position
      # @return [Array<Hash>] { snd:, s:, rel: [rangs dans seq] }
      def meilleure_par_son(seq, prob, t_min, entrelacs = nil)
        groups = groupes(seq)
        cands = []
        PASSES.times do
          nouvelles = une_passe(groups, seq, prob, t_min, occupees(cands, entrelacs, :rel))
          break if nouvelles == cands

          cands = nouvelles
        end
        cands
      end

      # { son => rangs } des sons présents 3 fois au moins.
      def groupes(seq)
        pos = Hash.new { |h, k| h[k] = [] }
        seq.each_with_index { |sons, i| Array(sons).uniq.each { |snd| pos[snd] << i } }
        pos.select { |_, rangs| rangs.size >= 3 }
      end

      # { rang => [sons] } : occurrences (champ +champ+) des suites d'au moins
      # +entrelacs+ (aucune si +entrelacs+ est nil).
      def occupees(cands, entrelacs, champ)
        return {} unless entrelacs

        cands.select { |c| c[:s] >= entrelacs }.each_with_object({}) do |c, acc|
          c[champ].each { |r| (acc[r] ||= []) << c[:snd] }
        end
      end

      # Une position prise par la suite d'un autre son, sans +snd+, n'est pas
      # un essai pour +snd+.
      def retiree?(sons, prises, snd) = !prises.nil? && !Array(sons).include?(snd) && prises.any? { |o| o != snd }

      # Suites de chaque son de +groups+ ; +prises+ { rang => [sons] } :
      # occurrences des suites fortes, retirées des essais des autres sons.
      def une_passe(groups, seq, prob, t_min, prises)
        groups.filter_map do |snd, pos|
          retirees = prises.empty? ? nil : retirees_cumulees(seq, prises, snd)
          score, first, last = meilleure_serie(pos, prob.call(snd), retirees)
          { snd: snd, s: score, rel: pos[first..last] } if score >= t_min
        end
      end

      # Nombre cumulé des rangs retirés des essais de +snd+ :
      # cumul[r] = rangs retirés avant r.
      def retirees_cumulees(seq, prises, snd)
        seq.each_index.with_object([0]) do |r, acc|
          acc << (acc.last + (retiree?(seq[r], prises[r], snd) ? 1 : 0))
        end
      end

      # Meilleure suite [surprise, premier, dernier] parmi les rangs +pos+
      # (au moins 3 occurrences dans la suite) ; +retirees+ (cumul) : rangs
      # qui ne comptent pas comme essais.
      def meilleure_serie(pos, prob, retirees = nil)
        best = [-1.0, 0, 2]
        (0...pos.size).each do |first|
          ((first + 2)...pos.size).each do |last|
            score = surprise(essais(pos, first, last, retirees), last - first + 1, prob)
            best = [score, first, last] if score > best[0]
          end
        end
        best
      end

      # Essais de la suite pos[first..last] : son étendue, moins les rangs retirés.
      def essais(pos, first, last, retirees)
        span = pos[last] - pos[first] + 1
        retirees ? span - (retirees[pos[last] + 1] - retirees[pos[first]]) : span
      end

      # −log10 P(X >= hits), X ~ Binomiale(trials, prob) (mémoïsé).
      def surprise(trials, hits, prob)
        @surprise ||= {}
        @surprise.clear if @surprise.size >= MEMO_MAX
        @surprise[[trials, hits, prob]] ||= -Math.log10([queue_binomiale(trials, hits, prob), 1e-300].max)
      end

      # P(X >= hits), X ~ Binomiale(trials, prob)
      def queue_binomiale(trials, hits, prob)
        (hits..trials).sum do |j|
          Math.exp(log_combinaisons(trials, j) + (j * Math.log(prob)) + ((trials - j) * Math.log(1 - prob)))
        end
      end

      # log C(total, chosen)
      def log_combinaisons(total, chosen)
        Math.lgamma(total + 1)[0] - Math.lgamma(chosen + 1)[0] - Math.lgamma(total - chosen + 1)[0]
      end

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :groupes, :retiree?, :une_passe, :retirees_cumulees, :meilleure_serie, :essais,
                           :queue_binomiale, :log_combinaisons
    end
  end
end

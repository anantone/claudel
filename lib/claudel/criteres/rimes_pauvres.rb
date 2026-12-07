# frozen_string_literal: true

module Claudel
  module Criteres
    # Rimes pauvres du critère :rimes (voir rimes.rb) : deux fins de vers en
    # syllabe ouverte qui ne partagent que leur voyelle (« aimé »/« pensé »,
    # « ami »/« fini »). Leur forme (voyelle + consonne d'appui : /me/, /se/)
    # diffère, si bien que le regroupement par forme ne les voit pas.
    module Rimes
      class << self
        # Fins de vers ouvertes de même voyelle et de formes différentes (même
        # forme : déjà une rime suffisante ou riche) ; paires consécutives,
        # valeur valeur_rime_pauvre.
        # @return [Array<Repetition>] vide si valeur_rime_pauvre est nil ou 0
        def rimes_pauvres(occurrences, cfg)
          valeur = cfg[:valeur_rime_pauvre].to_f
          return [] unless valeur.positive?

          fins_ouvertes(occurrences).group_by(&:voyelle).filter_map do |voyelle, list|
            repetition_pauvre(voyelle, list.sort_by { |o| [o.vers, o.debut] }, valeur, cfg)
          end
        end

        # @return [Array<OccurrencePosition>] fins de vers en syllabe ouverte
        def fins_ouvertes(occurrences)
          occurrences.select { |o| o.classe == :fin_de_vers && o.voyelle }
        end

        # @param sorted [Array<OccurrencePosition>] fins de vers de +voyelle+, dans l'ordre
        # @return [Repetition, nil] nil si aucune paire de formes différentes
        def repetition_pauvre(voyelle, sorted, valeur, cfg)
          pairs = sorted.each_cons(2).reject { |a, b| a.forme == b.forme }
                        .map { |a, b| detail_paire(a, b, valeur, cfg) }
          return nil if pairs.empty?

          Repetition.new(forme: voyelle, valeur: valeur, occurrences: sorted, paires: pairs,
                         total: pairs.sum { |p| p[:contribution] }, pauvre: true)
        end
      end

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :rimes_pauvres, :fins_ouvertes, :repetition_pauvre
    end
  end
end

# frozen_string_literal: true

module Claudel
  module Insistance
    # Choix des insistances candidates (voir insistance.rb, étape 4) : par surprise
    # décroissante, sans chevauchement pour un même son. Une candidate qui
    # chevauche une insistance déjà prise de ce son (fenêtres voisines) s'y fond
    # si la réunion est au moins aussi surprenante, et sinon tombe : une
    # insistance ne s'arrête pas au bord d'une fenêtre (dioptre4 : le /l/ de
    # « soleil » rejoint celui de « les alouettes … l'ombre »).
    module Selection
      module_function

      # @param cands [Array<Hash>] candidates { snd:, s:, idx:, p:, etendue:, fenetre: }
      # @return [Array<Hash>] candidates retenues (éventuellement fondues)
      def glouton(cands)
        taken = Hash.new { |h, k| h[k] = [] }
        cands.sort_by { |c| [-c[:s], c[:fenetre]] }.select { |c| prendre(taken[c[:snd]], c) }
      end

      # Prend +cand+ s'il ne chevauche aucune insistance déjà prise pour ce son,
      # ou le fond dans la seule qu'il chevauche.
      def prendre(taken, cand)
        others = taken.select { |other| other[:idx].intersect?(cand[:idx]) }
        return taken << cand if others.empty?

        fusionner(others.first, cand, taken - others) if others.size == 1
        false
      end

      # Réunit +cand+ à +garde+ (en place) si la suite réunie est au moins
      # aussi surprenante et ne touche aucune des +autres+ insistances de ce son.
      def fusionner(garde, cand, autres)
        idx = (garde[:idx] | cand[:idx]).sort
        return if autres.any? { |other| other[:idx].intersect?(idx) }

        span = idx.last - idx.first + 1
        s = Statistiques.surprise(span, idx.size, garde[:p])
        garde.merge!(idx: idx, s: s, etendue: span) if s >= garde[:s]
      end
    end
  end
end

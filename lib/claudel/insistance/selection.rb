# frozen_string_literal: true

module Claudel
  module Insistance
    # Choix des insistances candidates (voir insistance.rb, étape 4) : par surprise
    # décroissante, sans chevauchement pour un même son. Une candidate qui
    # chevauche une insistance déjà prise de ce son (fenêtres voisines) s'y fond
    # si la réunion est au moins aussi surprenante, et sinon tombe : une
    # insistance ne s'arrête pas au bord d'une fenêtre (dioptre4 : le /l/ de
    # « soleil » rejoint celui de « les alouettes … l'ombre »). Dans les deux
    # cas, la candidate écartée garde dans +:dans+ l'insistance qui l'a prise :
    # sa part dans sa fenêtre revient à celle-ci (Analyse#score_fenetres).
    # @private
    module Selection
      module_function

      # @param cands [Array<Hash>] candidates { snd:, s:, idx:, p:, etendue:, fenetre: }
      #   d'une même position (voyelle ou consonne)
      # @param entrelacs [Float] surprise d'une candidate dont les occurrences
      #   ne comptent pas comme essais d'un autre son (Statistiques.meilleure_par_son)
      # @param garder [#call, nil] (positions, idx) -> positions qui comptent
      #   dans la réunion +idx+ (sans les mots répétés, Fenetres#sans_mots_repetes) ;
      #   nil : toutes
      # @return [Array<Hash>] candidates retenues (éventuellement fondues)
      def glouton(cands, entrelacs = nil, garder = nil)
        taken = Hash.new { |h, k| h[k] = [] }
        ctx = { occupees: Statistiques.occupees(cands, entrelacs, :idx), garder: garder || ->(pos, _idx) { pos } }
        cands.sort_by { |c| [-c[:s], c[:fenetre]] }.select { |c| prendre(taken[c[:snd]], c, ctx) }
      end

      # Prend +cand+ s'il ne chevauche aucune insistance déjà prise pour ce son,
      # ou le fond dans celle qu'il chevauche.
      def prendre(taken, cand, ctx)
        others = taken.select { |other| other[:idx].intersect?(cand[:idx]) }
        return taken << cand if others.empty?

        cand[:dans] = others.max_by { |other| other[:s] }
        fusionner(others.first, cand, taken - others, ctx) if others.size == 1
        false
      end

      # Réunit +cand+ à +garde+ (en place), si la réunion ne touche aucune des
      # +autres+ insistances de ce son : ses occurrences s'y ajoutent
      # (« fleurs leurs odeurs senteurs » et « odeurs senteurs splendeur » font
      # une insistance) ; sa surprise et son étendue sont celles de la
      # réunion si elle est au moins aussi surprenante, sinon elles restent.
      # La surprise de la réunion ne compte ni les mots répétés (+ctx[:garder]+)
      # ni, comme essais, les occurrences des suites fortes d'autres sons
      # (+ctx[:occupees]+ : { indice => [sons] }, Statistiques.meilleure_par_son).
      def fusionner(garde, cand, autres, ctx)
        idx = (garde[:idx] | cand[:idx]).sort
        return if autres.any? { |other| other[:idx].intersect?(idx) }

        s = surprise_de(idx, garde, ctx)
        garde.merge!(s: s, etendue: idx.last - idx.first + 1) if s >= garde[:s]
        garde[:idx] = idx
      end

      def surprise_de(idx, garde, ctx)
        etendue = ctx[:garder].call((idx.first..idx.last).to_a, idx)
        hits = idx & etendue
        Statistiques.surprise(essais(etendue, hits, garde[:snd], ctx[:occupees]), hits.size, garde[:p])
      end

      # Essais : les positions de +etendue+, moins celles prises par d'autres
      # sons dans +occupees+ ({ indice => [sons] }), sauf les occurrences +hits+.
      def essais(etendue, hits, snd, occupees)
        presentes = hits.to_h { |i| [i, true] } # une insistance fondue de proche en proche en compte des centaines
        etendue.count { |i| presentes[i] || (occupees[i] || []).all? { |o| o == snd } }
      end

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :prendre, :surprise_de, :essais
    end
  end
end

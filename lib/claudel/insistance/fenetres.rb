# frozen_string_literal: true

module Claudel
  module Insistance
    # Fenêtres d'un poème (voir insistance.rb, étape 2) : une par vers, le vers
    # avec les syllabes qui le précèdent et le suivent, sur un ou plusieurs
    # vers. Elles se mesurent en syllabes hors e caducs ; les e caducs
    # qu'elles enjambent ne sont des positions que pour la consonne
    # (Insistance.position?).
    class Fenetres
      # @param emplacements [Array<Emplacement>] positions du poème
      # @param cfg [Hash] réglages (debord, fenetre_min, pas_min, penalite_mot_fonctionnel)
      def initialize(emplacements, cfg)
        @emplacements = emplacements
        @cfg = cfg
      end

      # @return [Array<Array<Integer>>] indices des positions (hors e caducs) de
      #   chaque fenêtre, dans l'ordre des vers
      def liste
        @liste ||= vers_tries.map { |v| fenetre(v) }
      end

      # Positions de +slot+ dans la fenêtre +indice+ : pour la consonne, les e
      # caducs qu'elle enjambe en plus ; sans les mots répétés (sans_mots_repetes,
      # +strict+ : aucun retour, même d'un mot grammatical).
      def positions(indice, slot, strict: false)
        fen = liste[indice]
        fen = (fen.first..fen.last).to_a unless slot == :voyelle || fen.empty?
        sans_mots_repetes(fen, strict: strict)
      end

      # Syllabes de la fenêtre +indice+ (hors e caducs et mots répétés), pour
      # la loi nulle.
      def taille(indice) = (@tailles ||= {})[indice] ||= sans_mots_repetes(liste[indice]).size

      # +positions+ sans les syllabes d'un mot qui répète un mot précédent de la
      # fenêtre (Insistance.meme_mot? : au pluriel près) : ni occurrences ni
      # essais. Un mot répété n'est pas une allitération (« Sa maman son papa /
      # ses mamans / ses papas… »). Un dérivé reste (« pourpre … pourprée » : la
      # pénalité de poids s'en charge).
      def sans_mots_repetes(positions, strict: false)
        vus = {}
        positions.reject do |i|
          e = @emplacements[i]
          repete = vus.except(e.id_mot).values.count { |mot| Insistance.meme_mot?(mot, e.mot) } >= permis(e.mot, strict)
          vus[e.id_mot] ||= e.mot
          repete
        end
      end

      # Positions qui comptent dans une réunion d'insistances (Selection.glouton) :
      # celles de la position +slot+, sans les mots répétés (sans aucun retour
      # si la réunion n'est faite que de mots grammaticaux).
      # @return [#call] (positions, idx) -> positions
      def garder(slot)
        lambda do |positions, idx|
          pos = positions.select { |i| Insistance.position?(@emplacements[i], slot) }
          sans_mots_repetes(pos, strict: Insistance.mots_fonctionnels?(@emplacements, idx))
        end
      end

      # Retours permis d'un mot dans une fenêtre : aucun, sauf pour un mot
      # grammatical, permis une fois (« qui … qui ») ; au-delà, il martèle
      # (« sa … sa … sa »). Avec penalite_mot_fonctionnel ou +strict+, aucun.
      def permis(mot, strict) = !strict && !@cfg[:penalite_mot_fonctionnel] && Unites.mot_fonctionnel?(mot) ? 2 : 1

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

      private

      # Positions de chaque vers, hors e caducs.
      def par_vers
        @par_vers ||= @emplacements.each_index.reject { |i| @emplacements[i].e_caduc }
                                   .group_by { |i| @emplacements[i].vers }
      end

      def vers_tries = par_vers.keys.sort

      # Le vers et +debord+ syllabes de chaque côté, prises sur autant de vers
      # voisins qu'il faut : des vers courts en apportent plusieurs.
      def fenetre(verse)
        own = par_vers[verse]
        spill = debord(own.size)
        first = rangs[own.first]
        avant(first, spill) + own + suite.slice(first + own.size, spill)
      end

      # Les +nombre+ positions avant le rang +rang+ de +suite+.
      def avant(rang, nombre) = suite[[rang - nombre, 0].max...rang]

      # Positions hors e caducs, dans l'ordre du poème.
      def suite = @suite ||= vers_tries.flat_map { |v| par_vers[v] }

      # Indice de position -> rang dans +suite+.
      def rangs = @rangs ||= suite.each_with_index.to_h

      # Syllabes prises à chaque voisin : debord, plus pour atteindre fenetre_min.
      def debord(taille) = [@cfg[:debord], ((@cfg[:fenetre_min] - taille) / 2.0).ceil].max
    end
  end
end

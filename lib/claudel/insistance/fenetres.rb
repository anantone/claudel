# frozen_string_literal: true

module Claudel
  module Insistance
    # Fenêtres d'un poème (voir insistance.rb, étape 2) : une par vers, le vers
    # avec les syllabes qui le précèdent et le suivent, sur un ou plusieurs
    # vers. Elles se mesurent en syllabes hors e caducs ; les e caducs
    # qu'elles enjambent ne sont des positions que pour la consonne
    # (Insistance.position?).
    # @private
    class Fenetres
      # @param emplacements [Array<Emplacement>] positions du poème
      # @param cfg [Hash] réglages (debord, fenetre_min, pas_min, penalite_mot_fonctionnel)
      def initialize(emplacements, cfg)
        @emplacements = emplacements
        @cfg = cfg
        # par mot : un poème redit les mêmes mots, et ces deux calculs
        # reviennent pour chaque paire de positions d'une fenêtre
        @formes = {}
        @fonctionnels = {}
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
        vus = {} # id_mot => forme du mot (Insistance.forme_mot)
        nombre = Hash.new(0) # forme => mots (id_mot) déjà vus sous cette forme
        positions.reject do |i|
          e = @emplacements[i]
          autres = autres_mots(vus, nombre, e.id_mot, forme_de(e.partie))
          autres.positive? && autres >= permis(e.partie, strict)
        end
      end

      # Positions qui comptent dans une réunion d'insistances (Selection.glouton) :
      # celles de la position +slot+, sans les mots répétés (sans aucun retour
      # si la réunion n'est faite que de mots grammaticaux).
      # @return [#call] (positions, idx) -> positions
      def garder(slot)
        lambda do |positions, idx|
          pos = positions.select { |i| Insistance.position?(@emplacements[i], slot) }
          sans_mots_repetes(pos, strict: mots_fonctionnels?(idx))
        end
      end

      # @return [Boolean] les positions +idx+ sont toutes dans des mots
      # grammaticaux (comme Insistance.mots_fonctionnels?, mémoïsé par mot)
      def mots_fonctionnels?(idx) = idx.all? { |i| fonctionnel?(@emplacements[i].partie) }

      # Retours permis d'un mot dans une fenêtre : aucun, sauf pour un mot
      # grammatical, permis une fois (« qui … qui ») ; au-delà, il martèle
      # (« sa … sa … sa »). Avec penalite_mot_fonctionnel ou +strict+, aucun.
      def permis(mot, strict) = !strict && !@cfg[:penalite_mot_fonctionnel] && fonctionnel?(mot) ? 2 : 1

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

      # Nombre des AUTRES mots déjà vus sous cette +forme+ ; le mot +id+ compte
      # ensuite parmi les mots vus, une fois, quel que soit son nombre de
      # syllabes. En comptant par forme plutôt qu'en comparant aux mots vus un
      # à un, une longue étendue (insistances fondues) reste linéaire.
      def autres_mots(vus, nombre, id, forme)
        return 0 unless forme

        connue = vus[id]
        autres = nombre[forme] - (connue == forme ? 1 : 0)
        unless connue
          vus[id] = forme
          nombre[forme] += 1
        end
        autres
      end

      # Forme de +mot+ pour la comparaison des mots répétés ; nil sans mot.
      def forme_de(mot) = mot && (@formes[mot] ||= Insistance.forme_mot(mot))

      def fonctionnel?(mot)
        @fonctionnels.fetch(mot) { @fonctionnels[mot] = Unites.mot_fonctionnel?(mot) }
      end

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

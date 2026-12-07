# frozen_string_literal: true

module Claudel
  module Insistance
    # Insistances d'un poème (voir insistance.rb, étapes 2 à 5).
    # @private
    class Analyse
      # @param emplacements [Array<Emplacement>] positions du poème
      # @param cfg [Hash] réglages (Criteres::Insistances::DEFAUTS[:insistances])
      # @param facteur_mot [#call] (mot1, mot2) -> 1.0 ou pénalité de mot
      def initialize(emplacements, cfg, facteur_mot)
        @emplacements = emplacements
        @cfg = cfg
        @poids = Poids.new(emplacements, cfg, facteur_mot)
        @normes = Normes.charger(cfg)
        @fenetres = Fenetres.new(emplacements, cfg)
      end

      # @return [Array<Cas>] insistances de total > 0, par total décroissant
      def insistances
        return [] if @emplacements.size < 3

        kept, dropped = selection
        peser(kept + dropped)
        score_fenetres(kept, dropped)
        retenues = kept.select { |c| c[:total].positive? }.sort_by { |c| -c[:total] }
        retenues.map { |c| Insistance.cas_de(c, @emplacements) }
      end

      private

      # [retenues, écartées] : les candidates de chaque position, choisies par
      # Selection.glouton ; les écartées (fondues dans une autre ou tombées)
      # comptent encore dans leur fenêtre (voir score_fenetres).
      def selection
        cands = EMPLACEMENTS.map { |slot| candidats(slot) }
        kept = EMPLACEMENTS.zip(cands).flat_map do |slot, cs|
          Selection.glouton(cs, @cfg[:entrelacs], @fenetres.garder(slot))
        end
        ids = kept.to_h { |c| [c, true] }.compare_by_identity
        [kept, cands.flatten(1).reject { |c| ids[c] }]
      end

      # Poids relatif de chaque insistance (moyenne de ses occurrences / poids
      # moyen d'une syllabe du poème).
      def peser(kept)
        mean_w = @emplacements.sum { |s| @poids.occurrence(s) } / @emplacements.size
        kept.each { |c| c[:poids] = @poids.insistance(c) / mean_w }
      end

      # Insistances candidates d'une position dans toutes les fenêtres.
      def candidats(slot)
        prob = ->(snd) { @normes[slot].fetch(snd, Normes::PROBA_RARE) }
        @fenetres.liste.each_index.flat_map { |wi| candidats_fenetre(slot, wi, prob) }
      end

      # Insistances candidates de la fenêtre +wi+ ; +prob+ : son -> fréquence
      # attendue (la norme du corpus).
      # Une suite faite de mots grammaticaux seuls se recalcule sans aucun
      # retour d'un même mot (« Sa son ses ses son sa son sans » : « sa son ses
      # sans ») : ce sont eux qui martèlent, pas le son.
      def candidats_fenetre(slot, window_idx, prob)
        cands = candidats_sur(@fenetres.positions(window_idx, slot), slot, window_idx, prob)
        return cands unless cands.any? { |c| @fenetres.mots_fonctionnels?(c[:idx]) }

        strictes = candidats_sur(@fenetres.positions(window_idx, slot, strict: true), slot, window_idx, prob)
                   .to_h { |c| [c[:snd], c] }
        cands.filter_map { |c| @fenetres.mots_fonctionnels?(c[:idx]) ? strictes[c[:snd]] : c }
      end

      def candidats_sur(fenetre, slot, window_idx, prob)
        sons = fenetre.map { |i| Insistance.sons_de(@emplacements[i], slot) }
        Statistiques.meilleure_par_son(sons, prob, @cfg[:t_min], @cfg[:entrelacs])
                    .map { |c| localiser(c, slot, fenetre, window_idx, prob) }
      end

      # Candidate d'une fenêtre, rapportée aux indices du poème.
      def localiser(cand, slot, fenetre, window_idx, prob)
        rel = cand[:rel]
        cand.merge(emplacement: slot, fenetre: window_idx, idx: rel.map { |r| fenetre[r] },
                   etendue: rel.last - rel.first + 1, p: prob.call(cand[:snd]))
      end

      # Par fenêtre : la meilleure insistance de voyelle et la meilleure de
      # consonne, moins la loi nulle de leur somme (comptée une fois) ;
      # l'excédent leur va au prorata. Chaque autre insistance de la fenêtre
      # (une deuxième allitération, une deuxième assonance) ajoute ce qui
      # dépasse la loi nulle de sa position seule : un effet de plus, si le
      # hasard ne le fait pas à lui seul. La part d'une candidate prise par une
      # fenêtre voisine (+dropped+ : fondue ailleurs ou écartée) revient à
      # l'insistance qui l'a prise (+:dans+), qui compte ainsi dans chaque
      # fenêtre qu'elle occupe.
      def score_fenetres(kept, dropped)
        kept.each { |c| c[:total] = 0.0 }
        (kept + dropped).group_by { |c| c[:fenetre] }.each do |wi, cands|
          share = @fenetres.part(wi)
          gains(cands, loi_de(wi, cands)).each { |c, gain| destinataire(c)[:total] += share * gain }
        end
      end

      # { candidate => excédent } d'une fenêtre (voir score_fenetres).
      def gains(cands, loi)
        paire = EMPLACEMENTS.filter_map { |slot| meilleure_de(cands, slot) }
        gains_paire(paire, loi[:paire]).merge(gains_autres(cands - paire, loi))
      end

      def meilleure_de(cands, slot) = cands.select { |c| c[:emplacement] == slot }.max_by { |c| pondere(c) }

      # Excédent de la paire sur sa loi nulle, réparti au prorata.
      def gains_paire(paire, loi)
        sum = paire.sum { |c| pondere(c) }
        excess = sum - seuil(loi)
        excess.positive? ? paire.to_h { |c| [c, excess * pondere(c) / sum] } : {}
      end

      # Excédent de chaque autre insistance sur la loi nulle de sa position.
      def gains_autres(autres, loi)
        autres.to_h { |c| [c, pondere(c) - seuil(loi[c[:emplacement]])] }.select { |_, gain| gain.positive? }
      end

      # Insistance retenue qui reçoit la part de +cand+ (elle-même, ou celle
      # qui l'a prise, de proche en proche).
      def destinataire(cand) = cand[:dans] ? destinataire(cand[:dans]) : cand

      # Loi nulle de la fenêtre +indice+, plus longue si une insistance fondue
      # (Selection.fusionner) la dépasse.
      def loi_de(indice, cands) = loi_nulle([@fenetres.taille(indice), *cands.map { |c| c[:etendue] }].max)

      def pondere(cand) = cand[:s] * cand[:poids]

      # Loi nulle d'une fenêtre de +length+ syllabes (Normes.table_nulle).
      def loi_nulle(length) = @normes[:null].fetch(length.clamp(Normes::LONGUEURS.min, Normes::LONGUEURS.max))

      # Moyenne + z0 écarts-types.
      def seuil(loi) = loi[0] + (@cfg[:z0] * loi[1])
    end
  end
end

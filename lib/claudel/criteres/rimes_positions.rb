# frozen_string_literal: true

module Claudel
  module Criteres
    # Occurrences du critère :rimes (voir rimes.rb) : la rime de chaque
    # position remarquable du poème, avec son poids et son mot.
    module Rimes
      class << self
        # Toutes les occurrences positionnelles du poème.
        # @return [Array<OccurrencePosition>]
        # @private
        def occurrences_positionnelles(poem, cfg)
          offset = 0
          poem.each_with_index.flat_map do |analysis, indice_vers|
            occ = positions_vers(analysis, indice_vers, offset, cfg)
            offset += Phonemes.nombre(analysis)
            occ
          end
        end

        # Occurrences positionnelles d'un vers. Une position dont la forme
        # n'atteint pas phones_min (syllabe d'un phone en tout début de vers,
        # sans phone précédent pour compléter) est ignorée.
        # @return [Array<OccurrencePosition>]
        def positions_vers(analysis, indice_vers, offset, cfg)
          classes = Positions.classes(analysis)
          niveaux = NiveauxMots.du_vers(analysis, classes, cfg)
          verse = contexte_vers(analysis, indice_vers, offset, niveaux)
          classes.filter_map do |syl_idx, klass|
            next unless niveaux[syl_idx].positive?

            occ = occurrence_a(verse, syl_idx, klass, cfg)
            occ if Phonemes.de_syllabe(occ.forme).size >= cfg[:phones_min]
          end
        end

        # @return [ContexteVers]
        def contexte_vers(analysis, indice_vers, offset, niveaux)
          phones_syl = analysis.sons.map(&:phones)
          mots = Unites.table_mots(analysis)
          ContexteVers.new(syllabes: analysis.syllabes, phones_syl: phones_syl,
                           debuts: Rime.debuts_syllabes(phones_syl), phones: phones_syl.flatten,
                           indice_vers: indice_vers, decalage: offset, debut_mot: Unites.debuts_mots(analysis),
                           contemporain: analysis.regime == :contemporain, niveaux: niveaux,
                           mots: mots, parties: PartiesMots.du_vers(analysis, mots))
        end

        # Occurrence positionnelle à la syllabe +syl_idx+, le e dit de son mot
        # laissé de côté ; son poids est celui de la position, réduit au niveau
        # du mot.
        # @param verse [ContexteVers]
        def occurrence_a(verse, syl_idx, klass, cfg)
          attaque = attaque_e_dit(verse, syl_idx)
          sons = sons_rime(verse, syl_idx, attaque, cfg)
          occ = OccurrencePosition.new(classe: klass, **verse.du_mot(syl_idx),
                                       poids: poids_position(verse, syl_idx, klass, cfg),
                                       vers: verse.indice_vers, debut: verse.decalage + verse.debuts[syl_idx],
                                       e_dit: attaque.positive?, rime: sons[:forme], **sons)
          occ.e_dit ? avec_ouverte(occ, sons_rime(verse, syl_idx, 0, cfg)) : occ
        end

        # Ce que la rime tient de ses sons ; +reste+ : phones pris à la syllabe
        # suivante (l'attaque du e dit).
        def sons_rime(verse, syl_idx, reste, cfg)
          debut = verse.debuts[syl_idx]
          taille = verse.phones_syl[syl_idx].size + reste
          { forme: Rime.forme(verse.phones, debut, taille, cfg[:phones_min]),
            fin: verse.decalage + debut + taille - 1, fin_mot: fin_mot(verse, syl_idx, reste),
            voyelle: Rime.voyelle_finale(verse.phones, debut, taille) }
        end

        # Poids d'une classe de position selon le régime du vers, réduit au
        # niveau du mot.
        def poids_position(verse, syl_idx, klass, cfg)
          poids = (verse.contemporain ? cfg[:poids_positions_contemporain] : cfg[:poids_positions])[klass]
          poids * verse.niveaux[syl_idx]
        end

        # Phones du mot de la syllabe +syl_idx+, de son début à la fin de la
        # syllabe, +reste+ phones de la suivante compris.
        def fin_mot(verse, syl_idx, reste)
          premier = verse.debuts[verse.debut_mot.fetch(syl_idx, syl_idx)]
          verse.phones[premier...(verse.debuts[syl_idx] + verse.phones_syl[syl_idx].size + reste)]
        end
      end

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :positions_vers, :contexte_vers, :occurrence_a, :sons_rime, :poids_position, :fin_mot
    end
  end
end

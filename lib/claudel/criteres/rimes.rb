# frozen_string_literal: true

require_relative '../phonemes'
require_relative '../unites'
require_relative '../positions'
require_relative '../rime'
require_relative '../criteres'

module Claudel
  module Criteres
    # Rimes et rimes internes (notes §3) : les échos aux positions
    # remarquables — fin de vers (rime), césure, fins de groupes (accent de
    # phrase ˈ et accent de mot ˌ). Les échos hors position sont au critère
    # :echos, les sons isolés au critère :insistances.
    # La forme d'une position est sa rime au sens du vers français : la
    # voyelle de la syllabe et ce qui la suit (« âtre » et « grisâtres » :
    # /atʁ/ ; « amour » et « toujours » : /uʁ/), l'attaque n'y entre pas.
    # Elle compte au moins phones_min = 2 phones : une voyelle finale seule
    # prend la consonne qui la précède (« blés » et « mêlés » : /le/), si bien
    # qu'une rime pauvre (voyelle seule : « ami »/« fini ») ne compte pas.
    # Poids par classe de position, selon le régime du vers
    # (Scansion::Accents::Analyse#regime) : en vers classique, fin de vers
    # 1.0, césure 0.7, fin de groupe 0.4 ; en vers contemporain, pas de
    # césure, et la fin de groupe, qui en tient lieu, pèse 0.7. Une paire de positions de même forme contribue
    # valeur × min(poids des deux positions) × proximité en vers, où la valeur
    # est le nombre de phones communs à la fin des deux mots, au moins ceux de
    # la forme : une rime riche (« chanté »/« enchanté » : /ʃɑ̃te/) vaut plus
    # qu'une rime suffisante (« chanté »/« porté » : /te/).
    #
    # Proximité en vers (notes §3) — règle classique « des deux couleurs »
    # (Cornulier, Art poëtique, 1995, p. 267) : une terminaison n'est jamais
    # séparée de son plus proche écho par plus d'un autre type de terminaison,
    # soit au plus 3 vers d'écart (abba). Jusqu'à plateau_rime = 3 vers,
    # poids plein : rimes plates (1), croisées (2), embrassées (3), tercets
    # ccd eed (3), ballade ababbcbc (≤ 2) ne perdent rien. Au-delà (« rime
    # distante », Purnelle, « Cocteau expérimentateur de la rime ») : volume
    # et distance se compensent — plus la rime est épaisse, plus elle porte
    # loin — d'où une décroissance exponentielle dont l'échelle croît avec la
    # longueur de la forme : e^(−(Δv − plateau) / (lambda · phones / phones_min)).
    # Sans cette décroissance, une forme répétée à 40 vers d'écart comptait
    # comme une rime plate, et la densité positionnelle croissait avec la
    # longueur du poème.
    module Rimes
      NOM = :rimes

      # Points de départ (notes §3/§6) — surchargeables via config.
      DEFAUTS = {
        poids_positions: { fin_de_vers: 1.0, cesure: 0.7, groupe: 0.4 },
        poids_positions_contemporain: { fin_de_vers: 1.0, groupe: 0.7 },
        phones_min: 2,
        ignorer_syllabes_fonctionnelles: true, # rime portée par un mot fonctionnel ignorée
        plateau_rime: 3, # écart (en vers) à poids plein : abba (règle des deux couleurs)
        lambda_rime: 4.0 # décroissance au-delà, en vers, pour une rime de phones_min phones ; nil = aucune
      }.freeze

      # Occurrence positionnelle : forme (rime) + classe de position + poids + mot ;
      # +fin_mot+ = phones du mot jusqu'à la fin de la syllabe (richesse de la rime).
      OccurrencePosition = Struct.new(:forme, :classe, :poids, :vers, :debut, :mot, :fin_mot,
                                      keyword_init: true)

      # Une forme répétée en position : occurrences + paires avec le poids retenu.
      Repetition = Struct.new(:forme, :valeur, :occurrences, :paires, :total, keyword_init: true)

      # Données d'un vers calculées une fois pour toutes ses positions.
      # +debut_mot+ : pour chaque syllabe, la première syllabe de son mot ;
      # +contemporain+ : le vers est analysé en régime contemporain.
      ContexteVers = Struct.new(:syllabes, :phones_syl, :debuts, :phones, :indice_vers, :decalage, :debut_mot,
                                :contemporain, keyword_init: true)

      class << self
        def cle = NOM

        # 1.0 ; 0.5 en vers contemporain, où les échos libres prennent la
        # place des rimes (poids 1.0)
        # @param regime [Symbol, nil] :classique, :contemporain (nil : classique)
        def poids_par_defaut(regime = nil) = regime == :contemporain ? 0.5 : 1.0

        # Score brut = somme des contributions de toutes les répétitions.
        # @param poem [Array<Scansion::Accents::Analyse>]
        # @param config [Hash] surcharges de DEFAUTS
        # @return [Float]
        def score_brut(poem, config = {})
          expliquer(poem, config).sum(&:total)
        end

        # Toutes les formes répétées en position, triées par contribution
        # décroissante — pour le rapport détaillé.
        # @return [Array<Repetition>]
        def expliquer(poem, config = {})
          cfg = Criteres.fusionner_reglages(DEFAUTS, config)
          reps = occurrences_positionnelles(poem, cfg).group_by(&:forme).filter_map do |form, list|
            construire_repetition(form, list, cfg)
          end
          reps.sort_by { |rep| [-rep.total, rep.forme] } # ex aequo : ordre stable
        end

        # @return [Repetition, nil] nil si la forme n'apparaît qu'une fois
        def construire_repetition(form, list, cfg = DEFAUTS)
          sorted = list.sort_by { |o| [o.vers, o.debut] }
          return nil if sorted.size < 2

          value = Phonemes.de_syllabe(form).size.to_f
          pairs = sorted.each_cons(2).map { |a, b| detail_paire(a, b, valeur_paire(a, b, value), cfg) }
          Repetition.new(forme: form, valeur: value, occurrences: sorted,
                         paires: pairs, total: pairs.sum { |p| p[:contribution] })
        end

        # Valeur d'une paire : les phones communs à la fin des deux mots, au
        # moins ceux de la forme (rime riche > rime suffisante).
        def valeur_paire(occ_a, occ_b, value)
          [value, Rime.suffixe_commun(occ_a.fin_mot, occ_b.fin_mot)].max
        end

        # Paire de positions consécutives : pondérée par le PLUS FAIBLE des deux
        # poids et par la proximité en vers (voir en-tête).
        def detail_paire(occ_a, occ_b, value, cfg = DEFAUTS)
          weight = [occ_a.poids, occ_b.poids].min
          distance = occ_b.vers - occ_a.vers
          prox = proximite_vers(distance, value, cfg)
          { premiere: occ_a, seconde: occ_b, poids: weight, ecart_vers: distance, proximite: prox,
            contribution: value * weight * prox }
        end

        # 1.0 jusqu'à plateau_rime vers d'écart, puis décroissance d'autant
        # plus lente que la forme est longue (+value+ phones).
        # @param distance [Integer] écart en vers (0 = même vers)
        # @return [Float]
        def proximite_vers(distance, value, cfg)
          excess = distance - cfg[:plateau_rime]
          return 1.0 if excess <= 0 || cfg[:lambda_rime].nil?

          scale = cfg[:lambda_rime].to_f * value / cfg[:phones_min]
          Math.exp(-excess / scale)
        end

        # Toutes les occurrences positionnelles du poème.
        # @return [Array<OccurrencePosition>]
        def occurrences_positionnelles(poem, cfg)
          offset = 0
          poem.each_with_index.flat_map do |analysis, indice_vers|
            occ = positions_vers(analysis, indice_vers, offset, cfg)
            offset += Phonemes.de_syllabes(analysis.syllabes).size
            occ
          end
        end

        # Occurrences positionnelles d'un vers. Une position dont la forme
        # n'atteint pas phones_min (syllabe d'un phone en tout début de vers,
        # sans phone précédent pour compléter) est ignorée.
        # @return [Array<OccurrencePosition>]
        def positions_vers(analysis, indice_vers, offset, cfg)
          verse = contexte_vers(analysis, indice_vers, offset)
          word_of = Unites.table_mots(analysis)
          Positions.classes(analysis).filter_map do |syl_idx, klass|
            word = word_of[syl_idx]
            next if cfg[:ignorer_syllabes_fonctionnelles] && Unites.mot_fonctionnel?(word)

            occ = occurrence_a(verse, syl_idx, klass, word, cfg)
            occ if Phonemes.de_syllabe(occ.forme).size >= cfg[:phones_min]
          end
        end

        # @return [ContexteVers]
        def contexte_vers(analysis, indice_vers, offset)
          phones_syl = analysis.syllabes.map { |s| Phonemes.de_syllabe(s) }
          ContexteVers.new(syllabes: analysis.syllabes, phones_syl: phones_syl,
                           debuts: debuts_syllabes(phones_syl), phones: phones_syl.flatten,
                           indice_vers: indice_vers, decalage: offset, debut_mot: Unites.debuts_mots(analysis),
                           contemporain: analysis.respond_to?(:regime) && analysis.regime == :contemporain)
        end

        # Indices locaux (en phones) de début de chaque syllabe d'un vers.
        def debuts_syllabes(phones_syl)
          starts = []
          pos = 0
          phones_syl.each do |ps|
            starts << pos
            pos += ps.size
          end
          starts
        end

        # Occurrence positionnelle à la syllabe +syl_idx+.
        # @param verse [ContexteVers]
        def occurrence_a(verse, syl_idx, klass, word, cfg)
          debut = verse.debuts[syl_idx]
          taille = verse.phones_syl[syl_idx].size
          OccurrencePosition.new(forme: Rime.forme(verse.phones, debut, taille, cfg[:phones_min]),
                                 classe: klass, poids: poids_position(verse, klass, cfg), vers: verse.indice_vers,
                                 debut: verse.decalage + debut, mot: word, fin_mot: fin_mot(verse, syl_idx))
        end

        # Poids d'une classe de position selon le régime du vers.
        def poids_position(verse, klass, cfg)
          (verse.contemporain ? cfg[:poids_positions_contemporain] : cfg[:poids_positions])[klass]
        end

        # Phones du mot de la syllabe +syl_idx+, de son début à la fin de la syllabe.
        def fin_mot(verse, syl_idx)
          premier = verse.debuts[verse.debut_mot.fetch(syl_idx, syl_idx)]
          verse.phones[premier...(verse.debuts[syl_idx] + verse.phones_syl[syl_idx].size)]
        end
      end
    end

    enregistrer(Rimes)
  end
end

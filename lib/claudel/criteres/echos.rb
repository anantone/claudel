# frozen_string_literal: true

require_relative '../phonemes'
require_relative '../unites'
require_relative '../inversions'
require_relative '../positions'
require_relative '../rime'
require_relative '../racines'
require_relative '../chaines'
require_relative '../niveaux_mots'
require_relative '../criteres'

module Claudel
  # Une répétition détaillée (critères echos, insistances) : l'unité, sa valeur,
  # ses occurrences, et le détail de chaque paire (ou l'insistance sonore).
  # +type+ : :syllabe, :inversee, ou :phone (insistance).
  Repetition = Struct.new(:type, :forme, :valeur, :occurrences, :paires, :total, :insistance, keyword_init: true)

  module Criteres
    # Échos de syllabes hors position (notes §2) : deux syllabes qui se
    # répondent n'importe où dans le poème, sauf quand les deux sont en
    # position (fin de vers, césure, fin de groupe) — ces paires-là sont des
    # rimes ou des rimes internes, comptées par le critère :rimes.
    #
    # - ÉCHO DE SYLLABES : même forme que la rime (Claudel::Rime) — la
    #   voyelle et ce qui la suit, avec la consonne d'appui d'une voyelle
    #   finale. Une paire vaut les phones communs à la fin des deux mots, au
    #   moins ceux de la forme : un écho riche (syllabe entière ou plus) vaut
    #   plus qu'un écho suffisant (voyelle + coda) ;
    # - INVERSION : une syllabe et sa lecture renversée autour de la voyelle
    #   (« stèle » … « leste ») ; elle vaut sa longueur en phones, comme un
    #   écho riche de même longueur. Seules les paires qui changent de sens
    #   comptent (deux « sœʁ » identiques sont un écho, pas une inversion).
    #
    # Chaque paire d'occurrences consécutives contribue
    #     valeur × proximité(d) × penalite_mot × niveau
    # avec d = distance ABSOLUE en phones, proximité(d) = (d/(d+a))·e^(−d/λ).
    # Les e caducs sont ignorés.
    #
    # Niveau (NiveauxMots) : le plus faible des deux mots ; un mot grammatical
    # se dit et fait écho, mais moins (« la », « dans » : 0.2). Un mot faible ne
    # défait ni ne sature l'écho de deux mots pleins qui l'entourent.
    #
    # Pénalité de mot (Racines.facteur) : même mot ou dérivé, ×penalite_mot ;
    # un mot et son composé (« armée »/« désarmée »), ×penalite_compose : ces
    # échos viennent de la racine autant que du son.
    # Saturation (Chaines.saturer) : la k-ième paire d'une chaîne proche de
    # même forme vaut ×k^(−saturation) ; la chaîne se rompt au-delà de
    # 2·lambda phones : une forme qui revient de loin en loin ne sature pas.
    module Echos
      NOM = :echos

      DEFAUTS = {
        phones_min: 2, # comme la rime : un écho fait au moins 2 phones
        proximite_a: 2.0, # proximité(d) = (d/(d+a)) · e^(−d/lambda)
        proximite_lambda: 40.0,
        penalite_mot: 0.1, # même mot ou dérivé -> ×0.1
        penalite_compose: 0.7, # un mot et son composé (« armée »/« désarmée ») -> ×0.7
        longueur_racine_min: 4, # préfixe commun >= 4 -> mots dérivés ; autant de lettres après un préfixe -> composé
        saturation: 0.5, # k-ième paire d'une chaîne de même forme -> ×k^(−saturation) ; 0 = aucune
        niveaux_mots: NiveauxMots::DEFAUTS, # écho porté par un mot grammatical : compté moins
        ignorer_syllabes_fonctionnelles: false # true : ignoré, sauf en fin de vers (claudel 1.3)
      }.freeze

      # Occurrence d'un écho de syllabe. +debut+, +fin+ : indices absolus en
      # phones ; +fin_mot+ : phones du mot jusqu'à la fin de la syllabe ;
      # +en_position+ : la syllabe est une fin de vers, une césure ou une fin
      # de groupe ; +niveau+ : ce que vaut le mot (NiveauxMots) ; +partie+ : le
      # mot comparé, +debut_forme+ : première syllabe de son verbe à pronoms,
      # nil pour tout autre mot (PartiesMots).
      Occurrence = Struct.new(:forme, :vers, :debut, :fin, :mot, :fin_mot, :en_position, :niveau, :partie,
                              :debut_forme, keyword_init: true)

      # Données d'un vers calculées une fois pour toutes ses syllabes :
      # +debuts+ = indice (local, en phones) du début de chaque syllabe, plus
      # la fin du vers ; +debut_mot+ = première syllabe du mot de chaque syllabe ;
      # +mots+, +parties+ : Unites.table_mots, PartiesMots.du_vers.
      # @private
      Contexte = Struct.new(:sons, :phones, :debuts, :mots, :debut_mot, :positions, :vers, :decalage,
                            :niveaux, :parties, keyword_init: true) do
        def e_caduc?(idx) = sons[idx].e_caduc

        # Forme d'écho de la syllabe +idx+ (voir Claudel::Rime).
        def forme(idx, min) = Rime.forme(phones, debuts[idx], sons[idx].phones.size, min)

        # Phones du mot de la syllabe +idx+, de son début à la fin de la syllabe.
        def fin_mot(idx) = phones[debuts[debut_mot.fetch(idx, idx)]...debuts[idx + 1]]

        # Ce que l'occurrence tient de son mot et de sa place.
        def du_mot(idx)
          { mot: mots[idx], partie: parties[idx], fin_mot: fin_mot(idx), en_position: positions.key?(idx),
            niveau: niveaux[idx],
            debut_forme: PartiesMots.debut_forme(mots[idx], parties[idx], debut_mot.fetch(idx, idx)) }
        end

        # Indices absolus (en phones) du premier et du dernier phone de la syllabe.
        def etendue(idx) = [decalage + debuts[idx], decalage + debuts[idx + 1] - 1]
      end

      class << self
        def cle = NOM

        # La moitié du poids des rimes (et de celui du rythme) : les rimes
        # font la moitié des échos, échos libres et insistances un quart chacun.
        # En vers contemporain, rimes et échos libres échangent leurs poids : la
        # rime y est rare, les échos de syllabes font l'essentiel du son.
        # @param regime [Symbol, nil] :classique, :contemporain (nil : classique)
        def poids_par_defaut(regime = nil) = regime == :contemporain ? 1.0 : 0.5

        # @return [Float]
        def score_brut(poem, config = {})
          expliquer(poem, config).sum(&:total)
        end

        # Échos et inversions répétés, par contribution décroissante.
        # @return [Array<Repetition>]
        def expliquer(poem, config = {})
          cfg = Criteres.fusionner_reglages(DEFAUTS, config)
          reps = occurrences(poem, cfg).group_by(&:forme).filter_map do |form, list|
            repetition_echo(form, list.sort_by(&:debut), cfg)
          end
          reps += inversions(poem, cfg)
          reps.sort_by { |rep| [-rep.total, rep.type.to_s, rep.forme] } # ex aequo : ordre stable
        end

        # Proximité en phones : pénalise la gémination (d = 1), culmine vers
        # d = 8, puis décroît (notes §2).
        # @param distance [Integer]
        # @return [Float]
        # @private
        def proximite(distance, cfg)
          d = distance.to_f
          (d / (d + cfg[:proximite_a].to_f)) * Math.exp(-d / cfg[:proximite_lambda].to_f)
        end

        # Occurrences d'écho de toutes les syllabes du poème (sauf e caducs,
        # mots de niveau 0, et formes sous phones_min).
        # @return [Array<Occurrence>]
        # @private
        def occurrences(poem, cfg)
          offset = 0
          poem.each_with_index.flat_map do |analysis, vers|
            ctx = contexte(analysis, vers, offset, cfg)
            offset += ctx.phones.size
            ctx.sons.each_index.filter_map { |i| occurrence(ctx, i, cfg) }
          end
        end

        private

        def contexte(analysis, vers, offset, cfg)
          sons = analysis.sons
          positions = Positions.classes(analysis)
          debuts = sons.each_with_object([0]) { |son, acc| acc << (acc.last + son.phones.size) }
          mots = Unites.table_mots(analysis)
          Contexte.new(sons: sons, phones: sons.flat_map(&:phones), debuts: debuts,
                       mots: mots, parties: PartiesMots.du_vers(analysis, mots),
                       debut_mot: Unites.debuts_mots(analysis),
                       positions: positions, vers: vers, decalage: offset,
                       niveaux: NiveauxMots.du_vers(analysis, positions, cfg))
        end

        # @return [Occurrence, nil]
        def occurrence(ctx, idx, cfg)
          return nil if ctx.e_caduc?(idx) || !ctx.niveaux[idx].positive?

          forme = ctx.forme(idx, cfg[:phones_min])
          return nil if trop_courte?(forme, cfg)

          debut, fin = ctx.etendue(idx)
          Occurrence.new(forme: forme, vers: ctx.vers, debut: debut, fin: fin, **ctx.du_mot(idx))
        end

        def trop_courte?(forme, cfg) = Phonemes.de_syllabe(forme).size < cfg[:phones_min]

        # @return [Repetition, nil]
        def repetition_echo(form, sorted, cfg)
          value = Phonemes.de_syllabe(form).size.to_f
          pairs = NiveauxMots.paires(sorted) do |liste|
            liste.each_cons(2).reject { |a, b| a.en_position && b.en_position }
                 .map { |a, b| detail_paire(a, b, valeur_echo(a, b, value), cfg) }
          end
          repetition(:syllabe, form, value, sorted, Chaines.saturer_par_niveau(pairs, cfg)) if pairs.any?
        end

        # Valeur d'un écho : les phones communs à la fin des deux mots, au
        # moins ceux de la forme (écho riche > écho suffisant).
        def valeur_echo(occ_a, occ_b, value)
          [value, Rime.suffixe_commun(occ_a.fin_mot, occ_b.fin_mot)].max
        end

        def repetition(type, form, value, occurrences, details)
          Repetition.new(type: type, forme: form, valeur: value, occurrences: occurrences,
                         paires: details, total: details.sum { |p| p[:contribution] })
        end

        def detail_paire(occ_a, occ_b, value, cfg)
          distance = occ_b.debut - occ_a.debut
          prox = proximite(distance, cfg)
          wfactor = PartiesMots.meme_forme?(occ_a, occ_b) ? 0.0 : Racines.facteur(occ_a.partie, occ_b.partie, cfg)
          niveau = [occ_a.niveau, occ_b.niveau].min
          { premiere: occ_a, seconde: occ_b, valeur: value, distance: distance, proximite: prox,
            facteur_mot: wfactor, niveau: niveau, contribution: value * prox * wfactor * niveau }
        end
      end
    end

    enregistrer(Echos)
  end
end

require_relative 'echos_inversions'

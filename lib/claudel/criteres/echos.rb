# frozen_string_literal: true

require_relative '../phonemes'
require_relative '../unites'
require_relative '../inversions'
require_relative '../positions'
require_relative '../rime'
require_relative '../racines'
require_relative '../chaines'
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
    #     valeur × proximité(d) × pénalité_mot
    # avec d = distance ABSOLUE en phones, proximité(d) = (d/(d+a))·e^(−d/λ).
    # Les syllabes de mots fonctionnels et les e caducs sont ignorés.
    #
    # Pénalité de mot : même mot, dérivé ou mot préfixé (Racines.meme_racine? :
    # « armée »/« désarmée ») ; ces échos viennent de la racine, pas du son.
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
        longueur_racine_min: 4, # préfixe commun >= 4, ou mot préfixé -> mots dérivés
        saturation: 0.5, # k-ième paire d'une chaîne de même forme -> ×k^(−saturation) ; 0 = aucune
        ignorer_syllabes_fonctionnelles: true
      }.freeze

      # Occurrence d'un écho de syllabe. +debut+, +fin+ : indices absolus en
      # phones ; +fin_mot+ : phones du mot jusqu'à la fin de la syllabe ;
      # +en_position+ : la syllabe est une fin de vers, une césure ou une fin
      # de groupe.
      Occurrence = Struct.new(:forme, :vers, :debut, :fin, :mot, :fin_mot, :en_position, keyword_init: true)

      # Données d'un vers calculées une fois pour toutes ses syllabes :
      # +debuts+ = indice (local, en phones) du début de chaque syllabe, plus
      # la fin du vers ; +debut_mot+ = première syllabe du mot de chaque syllabe.
      # @private
      Contexte = Struct.new(:sons, :phones, :debuts, :mots, :debut_mot, :positions, :vers, :decalage,
                            keyword_init: true) do
        def e_caduc?(idx) = sons[idx].e_caduc

        # Forme d'écho de la syllabe +idx+ (voir Claudel::Rime).
        def forme(idx, min) = Rime.forme(phones, debuts[idx], sons[idx].phones.size, min)

        # Phones du mot de la syllabe +idx+, de son début à la fin de la syllabe.
        def fin_mot(idx) = phones[debuts[debut_mot.fetch(idx, idx)]...debuts[idx + 1]]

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
        # d ≈ 9, puis décroît (notes §2).
        # @param distance [Integer]
        # @return [Float]
        # @private
        def proximite(distance, cfg)
          d = distance.to_f
          (d / (d + cfg[:proximite_a].to_f)) * Math.exp(-d / cfg[:proximite_lambda].to_f)
        end

        # 1.0, ou penalite_mot si même mot ou mot dérivé.
        def facteur_mot(word1, word2, cfg)
          Racines.meme_racine?(word1, word2, cfg[:longueur_racine_min]) ? cfg[:penalite_mot] : 1.0
        end

        # Occurrences d'écho de toutes les syllabes du poème (sauf e caducs,
        # mots fonctionnels, et formes sous phones_min).
        # @return [Array<Occurrence>]
        # @private
        def occurrences(poem, cfg)
          offset = 0
          poem.each_with_index.flat_map do |analysis, vers|
            ctx = contexte(analysis, vers, offset)
            offset += ctx.phones.size
            ctx.sons.each_index.filter_map { |i| occurrence(ctx, i, cfg) }
          end
        end

        private

        def contexte(analysis, vers, offset)
          sons = analysis.sons
          debuts = sons.each_with_object([0]) { |son, acc| acc << (acc.last + son.phones.size) }
          Contexte.new(sons: sons, phones: sons.flat_map(&:phones), debuts: debuts,
                       mots: Unites.table_mots(analysis), debut_mot: Unites.debuts_mots(analysis),
                       positions: Positions.classes(analysis), vers: vers, decalage: offset)
        end

        # @return [Occurrence, nil]
        def occurrence(ctx, idx, cfg)
          return nil if ctx.e_caduc?(idx) || ignoree?(ctx, idx, cfg)

          forme = ctx.forme(idx, cfg[:phones_min])
          return nil if trop_courte?(forme, cfg)

          debut, fin = ctx.etendue(idx)
          Occurrence.new(forme: forme, vers: ctx.vers, debut: debut, fin: fin, mot: ctx.mots[idx],
                         fin_mot: ctx.fin_mot(idx), en_position: ctx.positions.key?(idx))
        end

        # Mot fonctionnel hors fin de vers (Unites.syllabe_ignoree?).
        def ignoree?(ctx, idx, cfg) = Unites.syllabe_ignoree?(ctx.mots[idx], ctx.positions[idx], cfg)

        def trop_courte?(forme, cfg) = Phonemes.de_syllabe(forme).size < cfg[:phones_min]

        # @return [Repetition, nil]
        def repetition_echo(form, sorted, cfg)
          pairs = sorted.each_cons(2).reject { |a, b| a.en_position && b.en_position }
          return nil if pairs.empty?

          value = Phonemes.de_syllabe(form).size.to_f
          details = Chaines.saturer(pairs.map { |a, b| detail_paire(a, b, valeur_echo(a, b, value), cfg) }, cfg)
          repetition(:syllabe, form, value, sorted, details)
        end

        # Valeur d'un écho : les phones communs à la fin des deux mots, au
        # moins ceux de la forme (écho riche > écho suffisant).
        def valeur_echo(occ_a, occ_b, value)
          [value, Rime.suffixe_commun(occ_a.fin_mot, occ_b.fin_mot)].max
        end

        # Inversions (Unites, type :inversee) : valeur = longueur en phones.
        # @return [Array<Repetition>]
        def inversions(poem, cfg)
          Inversions.du_poeme(poem).group_by(&:forme).filter_map do |form, units|
            gardees = units.sort_by(&:debut).reject { |u| Unites.syllabe_ignoree?(u.mot, nil, cfg) }
            repetition_inversion(form, gardees, cfg)
          end
        end

        def repetition_inversion(form, units, cfg)
          pairs = units.each_cons(2).reject { |a, b| a.lecture == b.lecture }
          return nil if pairs.empty?

          value = Phonemes.de_syllabe(Unites.lectures_inversion(form).first).size.to_f
          repetition(:inversee, form, value, units, pairs.map { |a, b| detail_paire(a, b, value, cfg) })
        end

        def repetition(type, form, value, occurrences, details)
          Repetition.new(type: type, forme: form, valeur: value, occurrences: occurrences,
                         paires: details, total: details.sum { |p| p[:contribution] })
        end

        def detail_paire(occ_a, occ_b, value, cfg)
          distance = occ_b.debut - occ_a.debut
          prox = proximite(distance, cfg)
          wfactor = facteur_mot(occ_a.mot, occ_b.mot, cfg)
          { premiere: occ_a, seconde: occ_b, valeur: value, distance: distance, proximite: prox,
            facteur_mot: wfactor, contribution: value * prox * wfactor }
        end
      end

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :facteur_mot
    end

    enregistrer(Echos)
  end
end

# frozen_string_literal: true

require_relative '../phonemes'
require_relative '../unites'
require_relative '../positions'
require_relative '../rime'
require_relative '../niveaux_mots'
require_relative '../racines'
require_relative '../chaines'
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
    # qu'une voyelle seule en commun (« ami »/« fini ») n'y suffit pas ; la rime
    # pauvre de fin de vers est comptée à part (voir plus bas). Un e caduc
    # prononcé n'y entre pas : « page » lu /pa.ʒə/ rime en /aʒ/ (rimes_e_dit.rb).
    # Poids par classe de position, selon le régime du vers
    # (Scansion::Accents::Analyse#regime) : en vers classique, fin de vers
    # 1.0, césure 0.7, fin de groupe 0.4 ; en vers contemporain, pas de
    # césure, et la fin de groupe, qui en tient lieu, pèse 0.7.
    # Une paire de positions de même forme contribue
    # valeur × min(poids des deux positions) × proximité en vers, où la valeur
    # est le nombre de phones communs à la fin des deux mots, au moins ceux de
    # la forme : une rime riche (« raison »/« floraison » : /ʁɛzɔ̃/) vaut plus
    # qu'une rime suffisante (« raison »/« poison » : /zɔ̃/). En fin de vers, deux
    # syllabes ouvertes qui ne partagent que leur voyelle font une rime
    # pauvre (« aimé »/« pensé », « ami »/« fini ») : valeur_rime_pauvre (1.0,
    # un phone ; nil ou 0 : ignorées). Seulement en fin de vers : aux fins de
    # groupe, une voyelle commune est trop souvent le hasard. Même valeur dans
    # les deux régimes : une rime pauvre reste une rime pauvre. Un mot qui rime
    # avec lui-même ou un dérivé (refrain, vers répété) vaut ×penalite_mot,
    # comme au critère :echos : ce n'est pas une rime, c'est une reprise ; un
    # mot qui rime avec son composé (« raison »/« déraison ») vaut
    # ×penalite_compose (Racines.facteur). Une rime portée par un mot
    # grammatical compte moins (NiveauxMots) : le poids de sa position est
    # multiplié par le niveau du mot.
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
        valeur_rime_pauvre: 1.0, # rime de la seule voyelle, en fin de vers ; nil ou 0 = ignorée
        niveaux_mots: NiveauxMots::DEFAUTS, # rime portée par un mot grammatical : comptée moins
        ignorer_syllabes_fonctionnelles: false, # true : ignorée, sauf en fin de vers (claudel 1.3)
        penalite_mot: 0.1, # même mot ou dérivé (refrain, « contact »/« contact ») -> ×0.1
        penalite_compose: 0.7, # un mot et son composé (« raison »/« déraison ») -> ×0.7
        longueur_racine_min: 4, # préfixe commun >= 4 -> mots dérivés ; autant de lettres après un préfixe -> composé
        facteur_e_dit: 0.7, # même rime, e caduc dit dans un seul des deux mots (« page »/« voyagent »)
        facteur_echo_e_dit: 0.3, # pareils seulement avec le e dit (« passe »/« pas ») ; nil ou 0 = ignorés
        plateau_rime: 3, # écart (en vers) à poids plein : abba (règle des deux couleurs)
        lambda_rime: 4.0 # décroissance au-delà, en vers, pour une rime de phones_min phones ; nil = aucune
      }.freeze
      # Réglages numériques que nil désactive (voir Claudel::Reglages).
      DESACTIVABLES = %i[valeur_rime_pauvre lambda_rime facteur_echo_e_dit].freeze

      # Occurrence positionnelle : forme (rime) + classe de position + poids + mot ;
      # +partie+ = le mot comparé, +debut_forme+ = première syllabe de son verbe
      # à pronoms, nil pour tout autre mot (PartiesMots) ;
      # +fin_mot+ = phones du mot jusqu'à la fin de la syllabe (richesse de la rime) ;
      # +voyelle+ = voyelle finale d'une syllabe ouverte (rime pauvre), sinon nil ;
      # +fin+ = indice absolu du dernier phone de la forme ; +e_dit+ : le mot a son
      # e caduc prononcé ; +rime+ : la forme sans ce e ; +ouverte+ : la même
      # occurrence, sa forme arrêtée à la syllabe (« page » : /pa/), nil sans e dit ;
      # +niveau+ : ce que vaut le mot (NiveauxMots), déjà compté dans +poids+.
      OccurrencePosition = Struct.new(:forme, :classe, :poids, :vers, :debut, :mot, :fin_mot, :voyelle,
                                      :fin, :e_dit, :rime, :ouverte, :niveau, :partie, :debut_forme,
                                      keyword_init: true)

      # Une forme répétée en position : occurrences + paires avec le poids retenu ;
      # +pauvre+ : rimes pauvres (forme = la voyelle commune) ; +e_dit+ : mots
      # pareils seulement avec le e dit.
      Repetition = Struct.new(:forme, :valeur, :occurrences, :paires, :total, :pauvre, :e_dit, keyword_init: true)

      # Données d'un vers calculées une fois pour toutes ses positions.
      # +debut_mot+ : pour chaque syllabe, la première syllabe de son mot ;
      # +contemporain+ : le vers est analysé en régime contemporain ; +niveaux+ :
      # NiveauxMots.du_vers ; +mots+, +parties+ : Unites.table_mots, PartiesMots.du_vers.
      # @private
      ContexteVers = Struct.new(:syllabes, :phones_syl, :debuts, :phones, :indice_vers, :decalage, :debut_mot,
                                :contemporain, :niveaux, :mots, :parties, keyword_init: true) do
        # Ce que l'occurrence de la syllabe +idx+ tient de son mot.
        def du_mot(idx)
          { mot: mots[idx], partie: parties[idx], niveau: niveaux[idx],
            debut_forme: PartiesMots.debut_forme(mots[idx], parties[idx], debut_mot.fetch(idx, idx)) }
        end
      end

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
          occurrences = occurrences_positionnelles(poem, cfg)
          reps = occurrences.group_by(&:forme).filter_map { |form, list| construire_repetition(form, list, cfg) }
          reps += rimes_pauvres(occurrences, cfg) + echos_e_dit(occurrences, cfg)
          reps.sort_by { |rep| [-rep.total, rang(rep), rep.forme] } # ex aequo : ordre stable
        end

        # Ordre des répétitions à égalité : rimes, rimes pauvres, échos au e dit.
        def rang(rep) = [rep.pauvre, rep.e_dit].index(true)&.succ || 0

        # @return [Repetition, nil] nil si la forme n'apparaît qu'une fois
        def construire_repetition(form, list, cfg = DEFAUTS)
          sorted = list.sort_by { |o| [o.vers, o.debut] }
          return nil if sorted.size < 2

          value = Phonemes.de_syllabe(form).size.to_f
          pairs = NiveauxMots.paires(sorted) do |liste|
            meler_e_dit(paires_voisines(liste, value, cfg), liste, value, cfg)
          end
          repetition(form, value, sorted, pairs)
        end

        def repetition(form, value, sorted, pairs, **genre)
          Repetition.new(forme: form, valeur: value, occurrences: sorted, paires: pairs,
                         total: pairs.sum { |p| p[:contribution] }, **genre)
        end

        def paires_voisines(sorted, value, cfg)
          sorted.each_cons(2).map { |a, b| paire_de_rimes(a, b, value, cfg) }
        end

        # Paire de même forme, à la valeur des phones qu'elle partage.
        def paire_de_rimes(occ_a, occ_b, value, cfg)
          detail_paire(occ_a, occ_b, valeur_paire(occ_a, occ_b, value), cfg)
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
          wfactor = PartiesMots.meme_forme?(occ_a, occ_b) ? 0.0 : Racines.facteur(occ_a.partie, occ_b.partie, cfg)
          { premiere: occ_a, seconde: occ_b, poids: weight, ecart_vers: distance, proximite: prox,
            facteur_mot: wfactor, contribution: value * weight * prox * wfactor }
        end

        # 1.0 jusqu'à plateau_rime vers d'écart, puis décroissance d'autant
        # plus lente que la forme est longue (+value+ phones).
        # @param distance [Integer] écart en vers (0 = même vers)
        # @return [Float]
        # @private
        def proximite_vers(distance, value, cfg)
          excess = distance - cfg[:plateau_rime]
          return 1.0 if excess <= 0 || cfg[:lambda_rime].nil?

          scale = cfg[:lambda_rime].to_f * value / cfg[:phones_min]
          Math.exp(-excess / scale)
        end
      end

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :rang, :construire_repetition, :repetition, :paires_voisines, :paire_de_rimes,
                           :valeur_paire, :detail_paire
    end

    enregistrer(Rimes)
  end
end

require_relative 'rimes_positions'
require_relative 'rimes_pauvres'
require_relative 'rimes_e_dit'

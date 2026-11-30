# frozen_string_literal: true

require_relative '../unites'
require_relative '../grappes'
require_relative '../criteres'

module Claudel
  module Criteres
    # Critère 1 — répétition phonétique GÉNÉRALE, hors position (notes §2).
    #
    # Deux parties :
    # - ASSONANCE ET ALLITÉRATION : grappes sonores locales (Claudel::Grappes,
    #   voir grappes.rb) — un son qui revient plus souvent que prévu dans la
    #   fenêtre d'un vers. Chaque grappe compte pour sa part de l'excédent de
    #   surprise de sa fenêtre, × grappes[:valeur]. Les phones répétés dans
    #   tout le poème (poids_unites voyelle et consonne) sont à 0 par défaut ;
    # - SYLLABES ET INVERSIONS, comptées par paires dans tout le poème :
    #   pour chaque unité présente k fois dans le poème : k−1 répétitions ;
    #   chaque répétition (paire d'occurrences
    # consécutives, triées par position) contribue
    #     valeur(unité) × proximité(d) × pénalité_mot
    # avec d = distance ABSOLUE en phones (indépendamment des vers).
    # Inversée : seules les paires consécutives qui changent de sens
    # comptent (« ʃɛʁ » … « ʁɛʃ ») ; deux occurrences lues dans le même sens
    # sont une répétition de syllabe, déjà comptée comme telle.
    module RepetitionGenerale
      NOM = :repetition_generale

      # Points de départ (notes §2/§6) — surchargeables via config.
      DEFAUTS = {
        # Distinction assonance/allitération (littérature : l'assonance est plus
        # proche de la rime, l'allitération consonantique moins automatique) :
        # voyelle > consonne ; :phone sert de repli si une classe manque.
        # Inversée = longueur en phones.
        poids_unites: { phone: 0.0, voyelle: 0.0, consonne: 0.0, syllabe: 1.5, inversee: :longueur },
        # grappes sonores (Claudel::Grappes) : value = poids d'un point de
        # surprise (−log10) ; fenêtre = vers + spill syllabes de chaque
        # voisin, au moins fenetre_min ; alpha = poids de la norme du corpus
        # (en syllabes) ; t_min = surprise minimale d'une grappe ; z0 =
        # écarts-types de la loi nulle retranchés ; poids d'occurrence
        # 1 + poids_accent (accent) + poids_initiale (début de mot) ;
        # normes = fichier de normes (défaut data/normes_sons.json)
        # value 4.0 : sur les corpus de data/, les grappes ont alors à peu près
        # le même écart-type que les répétitions de syllabes et d'inversions.
        grappes: { valeur: 4.0, debord: 3, fenetre_min: 16, alpha: 60.0, t_min: 1.0, z0: 0.5,
                   poids_accent: 0.5, poids_initiale: 0.5, penalite_mot_fonctionnel: false, normes: nil },
        proximite_a: 2.0, # proximité(d) = (d/(d+a)) · e^(−d/lambda)
        proximite_lambda: 40.0,
        penalite_mot: 0.1, # même mot ou dérivé -> ×0.1
        longueur_racine_min: 4, # préfixe commun >= 4 -> mots dérivés
        ignorer_syllabes_fonctionnelles: true, # syllabes/inversées de mots fonctionnels ignorées
        phones_fonctionnels_intra_vers: true # phones de mots fonctionnels : seulement en paire intra-vers
      }.freeze

      # Une unité répétée : ses occurrences + le détail de chaque paire
      # (distance, proximité, pénalité de mot, contribution). Une grappe
      # sonore est une Repetition de type :phone sans paires, avec +grappe+
      # (Claudel::Grappes::Grappe) ; +valeur+ = son poids.
      Repetition = Struct.new(:type, :forme, :valeur, :occurrences, :paires, :total, :grappe, keyword_init: true)

      class << self
        def cle = NOM

        def poids_par_defaut = 1.0

        # Score brut = somme des contributions de toutes les répétitions.
        # @param poem [Array<Scansion::Accents::Analyse>]
        # @param config [Hash] surcharges de DEFAUTS
        # @return [Float]
        def score_brut(poem, config = {})
          expliquer(poem, config).sum(&:total)
        end

        # Toutes les répétitions du poème (unités présentes >= 2 fois),
        # triées par contribution décroissante — pour le rapport détaillé.
        # @param poem [Array<Scansion::Accents::Analyse>]
        # @param config [Hash]
        # @return [Array<Repetition>]
        def expliquer(poem, config = {})
          cfg = Criteres.fusionner_reglages(DEFAUTS, config)
          reps = Unites.occurrences(poem).filter_map do |(type, form), units|
            next if type == :phone && poids_phones_nuls?(cfg)

            construire_repetition(type, form, units.sort_by(&:debut), cfg)
          end
          reps += grappes(poem, cfg)
          reps.sort_by { |rep| [-rep.total, rep.type.to_s, rep.forme] } # ex aequo : ordre stable
        end

        # Grappes sonores du poème, en Repetition (type :phone, sans paires).
        # @return [Array<Repetition>]
        def grappes(poem, cfg)
          gcfg = cfg[:grappes]
          return [] unless gcfg[:valeur].to_f.positive?

          factor = ->(w1, w2) { facteur_mot_grappe(w1, w2, cfg) }
          Grappes.du_poeme(poem, gcfg, factor).map do |g|
            Repetition.new(type: :phone, forme: g.forme, valeur: g.poids, occurrences: g.occurrences,
                           paires: [], total: g.total * gcfg[:valeur], grappe: g)
          end
        end

        # Pénalité de mot répété dans une grappe : un mot grammatical répété
        # (« qui… qui », « les… les ») garde tout son poids, sauf si
        # grappes.penalite_mot_fonctionnel — son retour fait partie du son du vers.
        def facteur_mot_grappe(word1, word2, cfg)
          return 1.0 if !cfg[:grappes][:penalite_mot_fonctionnel] && Unites.mot_fonctionnel?(word2)

          facteur_mot(word1, word2, cfg)
        end

        # Phones répétés dans tout le poème désactivés (calcul par grappes).
        def poids_phones_nuls?(cfg)
          cfg[:poids_unites].values_at(:phone, :voyelle, :consonne).all? { |w| w.to_f.zero? }
        end

        # @param sorted [Array<Unite>] occurrences triées par position
        # @return [Repetition, nil] nil si l'unité n'apparaît qu'une fois
        def construire_repetition(type, form, sorted, cfg)
          units = filtrer_occurrences(type, sorted, cfg)
          return nil if units.size < 2

          value = valeur_unite(type, form, cfg[:poids_unites])
          pairs = paires_repetees(type, units).map { |a, b| detail_paire(type, a, b, value, cfg) }
          return nil if pairs.empty? # inversée jamais lue dans les deux sens

          Repetition.new(type: type, forme: form, valeur: value, occurrences: units,
                         paires: pairs, total: pairs.sum { |p| p[:contribution] })
        end

        # Paires d'occurrences consécutives qui forment une répétition : toutes,
        # sauf pour une inversée, où seules comptent celles qui changent de
        # sens (deux « sœʁ » identiques ne sont pas une inversion).
        # @param units [Array<Unite>] occurrences triées par position
        # @return [Array<Array(Unite, Unite)>]
        def paires_repetees(type, units)
          pairs = units.each_cons(2).to_a
          type == :inversee ? pairs.reject { |a, b| a.lecture == b.lecture } : pairs
        end

        # Retire les occurrences de mots fonctionnels pour les unités
        # syllabiques (syllabe / inversée) — notes §2.
        # @return [Array<Unite>]
        def filtrer_occurrences(type, sorted, cfg)
          return sorted unless type != :phone && cfg[:ignorer_syllabes_fonctionnelles]

          sorted.reject { |u| mot_fonctionnel?(u.mot) }
        end

        # Détail d'une paire d'occurrences consécutives (k−1 paires pour k occ.).
        # Un phone de mot fonctionnel en paire INTER-vers est ignoré (notes §2) ;
        # en paire intra-vers, il compte.
        def detail_paire(type, unit_a, unit_b, value, cfg)
          distance = unit_b.debut - unit_a.debut
          prox = proximite(distance, cfg)
          wfactor = facteur_mot(unit_a.mot, unit_b.mot, cfg)
          contribution = value * prox * wfactor
          contribution = 0.0 if paire_phones_ignoree?(type, unit_a, unit_b, cfg)
          { premiere: unit_a, seconde: unit_b, distance: distance, proximite: prox,
            facteur_mot: wfactor, contribution: contribution }
        end

        # Paire de phones hors d'un même vers et impliquant un mot fonctionnel.
        def paire_phones_ignoree?(type, unit_a, unit_b, cfg)
          return false unless type == :phone && cfg[:phones_fonctionnels_intra_vers]
          return false if unit_a.vers == unit_b.vers

          mot_fonctionnel?(unit_a.mot) || mot_fonctionnel?(unit_b.mot)
        end

        # @return [Boolean] mot fonctionnel — voir Unites.mot_fonctionnel?
        def mot_fonctionnel?(word)
          Unites.mot_fonctionnel?(word)
        end

        # Point de départ (notes §2) : pénalise les répétitions TROP PROCHES
        # (d = 1, gémination), culmine vers d ≈ 9 phones, puis décroît —
        # 3 fois dans un vers pèse plus que 3 fois dans un poème de 50 vers.
        # @param distance [Integer] distance absolue en phones
        # @return [Float]
        def proximite(distance, cfg)
          # to_f : un réglage entier (ex. proximite_lambda: 60) ne doit pas
          # basculer en division entière
          d = distance.to_f
          a = cfg[:proximite_a].to_f
          (d / (d + a)) * Math.exp(-d / cfg[:proximite_lambda].to_f)
        end

        # Valeur d'un type d'unité ; :longueur -> longueur en phones (inversée :
        # longueur d'un des deux sens de « ʁɛʃ↔ʃɛʁ »).
        # Un phone est valorisé selon sa classe : :voyelle (assonance) ou
        # :consonne (allitération), avec :phone comme repli.
        def valeur_unite(type, form, weights)
          unit_key = type == :phone ? classe_phone(form) : type
          weight = weights.key?(unit_key) ? weights[unit_key] : weights[:phone]
          return weight.to_f unless weight == :longueur

          reading = type == :inversee ? Unites.lectures_inversion(form).first : form
          Phonemes.de_syllabe(reading).size.to_f
        end

        # Classe d'un phone : :voyelle ou :consonne.
        def classe_phone(phone)
          Phonemes.voyelle?(phone) ? :voyelle : :consonne
        end

        # 1.0, ou penalite_mot si les deux occurrences viennent du même mot
        # ou de mots dérivés (préfixe commun >= longueur_racine_min — heuristique).
        def facteur_mot(word1, word2, cfg)
          return 1.0 unless identique_ou_derive?(word1, word2, cfg[:longueur_racine_min])

          cfg[:penalite_mot]
        end

        # @return [Boolean] même mot ou mots dérivés — voir Unites.identique_ou_derive?
        def identique_ou_derive?(word1, word2, root_min) = Unites.identique_ou_derive?(word1, word2, root_min)
      end
    end

    enregistrer(RepetitionGenerale)
  end
end

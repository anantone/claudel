# frozen_string_literal: true

require_relative '../unites'
require_relative '../grappes'
require_relative '../criteria'

module Claudel
  module Criteria
    # Critère 1 — répétition phonétique GÉNÉRALE, hors position (notes §2).
    #
    # Deux parties :
    # - ASSONANCE ET ALLITÉRATION : grappes sonores locales (Claudel::Grappes,
    #   voir grappes.rb) — un son qui revient plus souvent que prévu dans la
    #   fenêtre d'un vers. Chaque grappe compte pour sa part de l'excédent de
    #   surprise de sa fenêtre, × grappes[:value]. Les phones répétés dans
    #   tout le poème (unit_weights voyelle et consonne) sont à 0 par défaut ;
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
      NAME = :repetition_generale

      # Points de départ (notes §2/§6) — surchargeables via config.
      DEFAULTS = {
        # Distinction assonance/allitération (littérature : l'assonance est plus
        # proche de la rime, l'allitération consonantique moins automatique) :
        # voyelle > consonne ; :phone sert de repli si une classe manque.
        # Inversée = longueur en phones.
        unit_weights: { phone: 0.0, voyelle: 0.0, consonne: 0.0, syllabe: 1.5, inversee: :length },
        # grappes sonores (Claudel::Grappes) : value = poids d'un point de
        # surprise (−log10) ; fenêtre = vers + spill syllabes de chaque
        # voisin, au moins window_min ; alpha = poids de la norme du corpus
        # (en syllabes) ; t_min = surprise minimale d'une grappe ; z0 =
        # écarts-types de la loi nulle retranchés ; poids d'occurrence
        # 1 + stress_weight (accent) + initial_weight (début de mot) ;
        # norms = fichier de normes (défaut data/normes_sons.json)
        # value 4.0 : sur les corpus de data/, les grappes ont alors à peu près
        # le même écart-type que les répétitions de syllabes et d'inversions.
        grappes: { value: 4.0, spill: 3, window_min: 16, alpha: 60.0, t_min: 1.0, z0: 0.5,
                   stress_weight: 0.5, initial_weight: 0.5, function_word_penalty: false, norms: nil },
        proximity_a: 2.0, # proximité(d) = (d/(d+a)) · e^(−d/lambda)
        proximity_lambda: 40.0,
        word_penalty: 0.1, # même mot ou dérivé -> ×0.1
        root_min_length: 4, # préfixe commun >= 4 -> mots dérivés
        drop_function_word_syllables: true, # syllabes/inversées de mots fonctionnels ignorées
        function_word_phones_intra_verse_only: true # phones de mots fonctionnels : seulement en paire intra-vers
      }.freeze

      # Une unité répétée : ses occurrences + le détail de chaque paire
      # (distance, proximité, pénalité de mot, contribution). Une grappe
      # sonore est une Repetition de type :phone sans paires, avec +grappe+
      # (Claudel::Grappes::Grappe) ; +value+ = son poids.
      Repetition = Struct.new(:type, :form, :value, :occurrences, :pairs, :total, :grappe, keyword_init: true)

      class << self
        def key = NAME

        def default_weight = 1.0

        # Score brut = somme des contributions de toutes les répétitions.
        # @param poem [Array<Scansion::Accents::Analysis>]
        # @param config [Hash] surcharges de DEFAULTS
        # @return [Float]
        def raw_score(poem, config = {})
          explain(poem, config).sum(&:total)
        end

        # Toutes les répétitions du poème (unités présentes >= 2 fois),
        # triées par contribution décroissante — pour le rapport détaillé.
        # @param poem [Array<Scansion::Accents::Analysis>]
        # @param config [Hash]
        # @return [Array<Repetition>]
        def explain(poem, config = {})
          cfg = Criteria.merge_config(DEFAULTS, config)
          reps = Units.occurrences(poem).filter_map do |(type, form), units|
            next if type == :phone && phone_weights_off?(cfg)

            build_repetition(type, form, units.sort_by(&:start), cfg)
          end
          reps += grappes(poem, cfg)
          reps.sort_by { |rep| [-rep.total, rep.type.to_s, rep.form] } # ex aequo : ordre stable
        end

        # Grappes sonores du poème, en Repetition (type :phone, sans paires).
        # @return [Array<Repetition>]
        def grappes(poem, cfg)
          gcfg = cfg[:grappes]
          return [] unless gcfg[:value].to_f.positive?

          factor = ->(w1, w2) { grappe_word_factor(w1, w2, cfg) }
          Grappes.of(poem, gcfg, factor).map do |g|
            Repetition.new(type: :phone, form: g.form, value: g.weight, occurrences: g.occurrences,
                           pairs: [], total: g.total * gcfg[:value], grappe: g)
          end
        end

        # Pénalité de mot répété dans une grappe : un mot grammatical répété
        # (« qui… qui », « les… les ») garde tout son poids, sauf si
        # grappes.function_word_penalty — son retour fait partie du son du vers.
        def grappe_word_factor(word1, word2, cfg)
          return 1.0 if !cfg[:grappes][:function_word_penalty] && Units.function_word?(word2)

          word_factor(word1, word2, cfg)
        end

        # Phones répétés dans tout le poème désactivés (calcul par grappes).
        def phone_weights_off?(cfg)
          cfg[:unit_weights].values_at(:phone, :voyelle, :consonne).all? { |w| w.to_f.zero? }
        end

        # @param sorted [Array<Unit>] occurrences triées par position
        # @return [Repetition, nil] nil si l'unité n'apparaît qu'une fois
        def build_repetition(type, form, sorted, cfg)
          units = filter_occurrences(type, sorted, cfg)
          return nil if units.size < 2

          value = unit_value(type, form, cfg[:unit_weights])
          pairs = repeated_pairs(type, units).map { |a, b| pair_detail(type, a, b, value, cfg) }
          return nil if pairs.empty? # inversée jamais lue dans les deux sens

          Repetition.new(type: type, form: form, value: value, occurrences: units,
                         pairs: pairs, total: pairs.sum { |p| p[:contribution] })
        end

        # Paires d'occurrences consécutives qui forment une répétition : toutes,
        # sauf pour une inversée, où seules comptent celles qui changent de
        # sens (deux « sœʁ » identiques ne sont pas une inversion).
        # @param units [Array<Unit>] occurrences triées par position
        # @return [Array<Array(Unit, Unit)>]
        def repeated_pairs(type, units)
          pairs = units.each_cons(2).to_a
          type == :inversee ? pairs.reject { |a, b| a.reading == b.reading } : pairs
        end

        # Retire les occurrences de mots fonctionnels pour les unités
        # syllabiques (syllabe / inversée) — notes §2.
        # @return [Array<Unit>]
        def filter_occurrences(type, sorted, cfg)
          return sorted unless type != :phone && cfg[:drop_function_word_syllables]

          sorted.reject { |u| function_word?(u.word) }
        end

        # Détail d'une paire d'occurrences consécutives (k−1 paires pour k occ.).
        # Un phone de mot fonctionnel en paire INTER-vers est ignoré (notes §2) ;
        # en paire intra-vers, il compte.
        def pair_detail(type, unit_a, unit_b, value, cfg)
          distance = unit_b.start - unit_a.start
          prox = proximite(distance, cfg)
          wfactor = word_factor(unit_a.word, unit_b.word, cfg)
          contribution = value * prox * wfactor
          contribution = 0.0 if phone_pair_skipped?(type, unit_a, unit_b, cfg)
          { from: unit_a, to: unit_b, distance: distance, proximite: prox,
            word_factor: wfactor, contribution: contribution }
        end

        # Paire de phones hors d'un même vers et impliquant un mot fonctionnel.
        def phone_pair_skipped?(type, unit_a, unit_b, cfg)
          return false unless type == :phone && cfg[:function_word_phones_intra_verse_only]
          return false if unit_a.verse == unit_b.verse

          function_word?(unit_a.word) || function_word?(unit_b.word)
        end

        # @return [Boolean] mot fonctionnel — voir Units.function_word?
        def function_word?(word)
          Units.function_word?(word)
        end

        # Point de départ (notes §2) : pénalise les répétitions TROP PROCHES
        # (d = 1, gémination), culmine vers d ≈ 9 phones, puis décroît —
        # 3 fois dans un vers pèse plus que 3 fois dans un poème de 50 vers.
        # @param distance [Integer] distance absolue en phones
        # @return [Float]
        def proximite(distance, cfg)
          # to_f : un réglage entier (ex. proximity_lambda: 60) ne doit pas
          # basculer en division entière
          d = distance.to_f
          a = cfg[:proximity_a].to_f
          (d / (d + a)) * Math.exp(-d / cfg[:proximity_lambda].to_f)
        end

        # Valeur d'un type d'unité ; :length -> longueur en phones (inversée :
        # longueur d'un des deux sens de « ʁɛʃ↔ʃɛʁ »).
        # Un phone est valorisé selon sa classe : :voyelle (assonance) ou
        # :consonne (allitération), avec :phone comme repli.
        def unit_value(type, form, weights)
          unit_key = type == :phone ? phone_class(form) : type
          weight = weights.key?(unit_key) ? weights[unit_key] : weights[:phone]
          return weight.to_f unless weight == :length

          reading = type == :inversee ? Units.inversion_readings(form).first : form
          Phonemes.of_syllable(reading).size.to_f
        end

        # Classe d'un phone : :voyelle ou :consonne.
        def phone_class(phone)
          Phonemes.vowel?(phone) ? :voyelle : :consonne
        end

        # 1.0, ou word_penalty si les deux occurrences viennent du même mot
        # ou de mots dérivés (préfixe commun >= root_min_length — heuristique).
        def word_factor(word1, word2, cfg)
          return 1.0 unless same_or_derived?(word1, word2, cfg[:root_min_length])

          cfg[:word_penalty]
        end

        # @return [Boolean] même mot ou mots dérivés — voir Units.same_or_derived?
        def same_or_derived?(word1, word2, root_min) = Units.same_or_derived?(word1, word2, root_min)
      end
    end

    register(RepetitionGenerale)
  end
end

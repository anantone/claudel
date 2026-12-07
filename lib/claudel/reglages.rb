# frozen_string_literal: true

module Claudel
  # Réglage refusé par Claudel::Reglages.verifier. Le message dit lequel et
  # pourquoi.
  class ReglageInvalide < ArgumentError; end

  # Les réglages d'une analyse : le +config+ de Claudel.score et de
  # Calibration.ajuster, les --regler et --poids de la ligne de commande.
  #
  # Sont connus :
  # - les réglages des critères enregistrés (la constante DEFAUTS de chacun ;
  #   tableau dans le README), sous-réglages compris ;
  # - +poids_criteres+ : { critère => poids }, des nombres positifs ou nuls ;
  # - +calibration+ : une Claudel::Calibration.
  #
  # Une valeur est du genre de son défaut : un nombre, true ou false, un Hash
  # de sous-réglages. nil désactive les réglages numériques que leur critère
  # nomme dans sa constante DESACTIVABLES (lambda_rime, pas_min…) ; un réglage
  # dont le défaut est nil est un chemin de fichier facultatif
  # (insistances.normes).
  #
  # Sans cette vérification, un réglage mal orthographié était ignoré, et une
  # valeur d'un autre genre changeait le score sans rien dire.
  module Reglages
    class << self
      # Réglages par défaut de tous les critères enregistrés, fusionnés.
      # @return [Hash]
      def par_defaut
        Criteres.tous.reduce({}) { |acc, critere| Criteres.fusionner_reglages(acc, critere::DEFAUTS) }
      end

      # @param config [Hash] réglages à vérifier
      # @return [Hash] +config+, tel quel
      # @raise [ReglageInvalide] clé inconnue, ou valeur d'un autre genre que celle attendue
      def verifier(config)
        raise ReglageInvalide, "réglages : attendu un Hash, reçu #{apercu(config)}" unless config.is_a?(Hash)

        defauts = config.empty? ? {} : par_defaut
        config.each { |cle, valeur| verifier_cle(cle, valeur, defauts) }
        config
      end

      private

      def verifier_cle(cle, valeur, defauts)
        case cle
        when :poids_criteres then verifier_poids(valeur)
        when :calibration then verifier_calibration(valeur)
        else verifier_reglage([cle], valeur, defauts)
        end
      end

      # @param chemin [Array<Symbol>] clés menant au réglage (ex. [:insistances, :debord])
      # @param defauts [Hash] défauts du niveau où se trouve chemin.last
      def verifier_reglage(chemin, valeur, defauts)
        attendu = defauts.fetch(chemin.last) { refuser_inconnu(chemin, defauts) }
        return verifier_sous_reglages(chemin, valeur, attendu) if attendu.is_a?(Hash)
        return verifier_nombre(chemin, valeur) if attendu.is_a?(Numeric)

        genre, convient = genre_attendu(attendu)
        refuser(chemin, valeur, genre) unless convient.call(valeur)
      end

      # Ce qu'on attend à la place d'un défaut qui n'est ni un Hash ni un
      # nombre : [sa description, le test d'une valeur].
      def genre_attendu(defaut)
        case defaut
        when true, false then ['true ou false', ->(v) { [true, false].include?(v) }]
        when nil then ['un chemin de fichier (String) ou nil', ->(v) { v.nil? || v.is_a?(String) }]
        else ["une valeur #{defaut.class}", ->(v) { v.is_a?(defaut.class) }]
        end
      end

      def verifier_sous_reglages(chemin, valeur, defauts)
        refuser(chemin, valeur, 'un Hash de sous-réglages') unless valeur.is_a?(Hash)
        valeur.each { |cle, v| verifier_reglage(chemin + [cle], v, defauts) }
      end

      def verifier_nombre(chemin, valeur)
        return if nombre?(valeur)

        desactivable = chemin.size == 1 && desactivables.include?(chemin.first)
        return if valeur.nil? && desactivable

        refuser(chemin, valeur, desactivable ? 'un nombre (nil le désactive)' : 'un nombre')
      end

      def verifier_poids(poids)
        refuser([:poids_criteres], poids, 'un Hash { critère => poids }') unless poids.is_a?(Hash)

        poids.each do |critere, valeur|
          unless Criteres[critere]
            raise ReglageInvalide, "critère inconnu dans poids_criteres : #{critere.inspect} " \
                                   "(critères : #{Criteres.tous.map(&:cle).join(', ')})"
          end
          next if nombre?(valeur) && !valeur.negative?

          refuser([:poids_criteres, critere], valeur, 'un nombre positif ou nul')
        end
      end

      def verifier_calibration(calibration)
        return if calibration.nil? || calibration.is_a?(Calibration)

        refuser([:calibration], calibration, 'une Claudel::Calibration (Calibration.charger, Calibration.reference)')
      end

      # Réglages numériques que nil désactive, déclarés par les critères.
      def desactivables
        Criteres.tous.flat_map { |c| c.const_defined?(:DESACTIVABLES, false) ? c::DESACTIVABLES : [] }
      end

      def nombre?(valeur) = valeur.is_a?(Numeric) && valeur.real? && valeur.finite?

      def refuser_inconnu(chemin, defauts)
        indice = chemin.last.is_a?(Symbol) ? '' : ' ; les clés sont des symboles'
        raise ReglageInvalide, "réglage inconnu : #{nom(chemin)}#{indice} (connus : #{defauts.keys.join(', ')})"
      end

      def refuser(chemin, valeur, attendu)
        raise ReglageInvalide, "réglage #{nom(chemin)} : attendu #{attendu}, reçu #{apercu(valeur)}"
      end

      # « insistances.debord », la notation de --regler.
      def nom(chemin) = chemin.join('.')

      # Valeur citée dans un message : courte, jamais un objet entier.
      def apercu(valeur)
        case valeur
        when Numeric, Symbol, true, false, nil then valeur.inspect
        when String then valeur.length > 40 ? "#{valeur[0, 40].inspect}…" : valeur.inspect
        else "un objet #{valeur.class}"
        end
      end
    end
  end
end

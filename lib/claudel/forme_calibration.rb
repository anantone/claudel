# frozen_string_literal: true

module Claudel
  # Forme d'un fichier de calibration lu par Calibration.charger. Sans elle, un
  # fichier mal formé passait le chargement et échouait au score de chaque
  # poème (« undefined method … for nil »), ou faisait planter la ligne de
  # commande (un tableau JSON au lieu d'un objet).
  #
  # Attendu : +n+ entier positif ; +stats+ non vide, chaque critère avec une
  # +moyenne+ finie, un +ecart_type+ fini, positif ou nul, et s'il y en a, 101
  # +centiles+ croissants ; +centiles_score+ absent, ou 101 nombres
  # croissants ; +reglages+ absent ou un objet ; +ajustement_longueur+ d'un
  # critère absent, ou { pente, log_moyen } finis ; +classes+ absent, ou deux
  # classes +courts+ et +longs+, chacune { n, stats } de même forme. Un critère
  # que la calibration ignore n'est pas une faute ici :
  # Calibration#centrer_reduire le dit au score (un critère ajouté peut venir
  # avec sa propre calibration).
  # @private
  module FormeCalibration
    module_function

    # @param data [Hash] JSON lu, clés en symboles
    # @raise [ArgumentError] avec ce qui ne va pas
    # @raise [KeyError] si +n+ ou +stats+ manque
    def verifier(data)
      verifier_n(data.fetch(:n))
      verifier_stats(data.fetch(:stats))
      verifier_centiles('centiles_score', data[:centiles_score]) unless data[:centiles_score].nil?
      raise ArgumentError, 'reglages : un objet est attendu' unless data.fetch(:reglages, {}).is_a?(Hash)

      verifier_classes(data[:classes]) unless data[:classes].nil?
    end

    # Facultatif (vers classique) : { courts: { n:, stats: }, longs: { n:, stats: } }.
    def verifier_classes(classes)
      unless classes.is_a?(Hash) && classes.keys.sort == %i[courts longs]
        raise ArgumentError, 'classes : un objet { courts, longs } est attendu'
      end

      classes.each do |nom, classe|
        raise ArgumentError, "classes.#{nom} : un objet { n, stats } est attendu" unless classe.is_a?(Hash)

        verifier_n(classe[:n])
        verifier_stats(classe[:stats])
      end
    end

    def verifier_n(nombre)
      return if nombre.is_a?(Integer) && nombre.positive?

      raise ArgumentError, "n : un entier positif est attendu, reçu #{nombre.inspect}"
    end

    def verifier_stats(stats)
      unless stats.is_a?(Hash) && !stats.empty?
        raise ArgumentError, 'stats : un objet { critère => statistiques } non vide est attendu'
      end

      stats.each { |cle, stat| verifier_stat(cle, stat) }
    end

    def verifier_stat(cle, stat)
      raise ArgumentError, "stats.#{cle} : un objet { moyenne, ecart_type } est attendu" unless stat.is_a?(Hash)
      raise ArgumentError, "stats.#{cle}.moyenne : un nombre est attendu" unless fini?(stat[:moyenne])
      unless fini?(stat[:ecart_type]) && !stat[:ecart_type].negative?
        raise ArgumentError, "stats.#{cle}.ecart_type : un nombre positif ou nul est attendu"
      end

      verifier_facultatifs(cle, stat)
    end

    # Centiles et ajustement à la longueur des vers (Calibration::AJUSTES_LONGUEUR).
    def verifier_facultatifs(cle, stat)
      verifier_centiles("stats.#{cle}.centiles", stat[:centiles]) unless stat[:centiles].nil?
      verifier_ajustement("stats.#{cle}.ajustement_longueur", stat[:ajustement_longueur])
    end

    # Facultatif : { pente, log_moyen } finis.
    def verifier_ajustement(nom, ajustement)
      return if ajustement.nil?
      return if ajustement.is_a?(Hash) && fini?(ajustement[:pente]) && fini?(ajustement[:log_moyen])

      raise ArgumentError, "#{nom} : un objet { pente, log_moyen } de nombres est attendu"
    end

    def verifier_centiles(nom, valeurs)
      ok = valeurs.is_a?(Array) && valeurs.size == 101 && valeurs.all? { |v| fini?(v) } &&
           valeurs.each_cons(2).all? { |a, b| a <= b }
      raise ArgumentError, "#{nom} : 101 nombres croissants sont attendus" unless ok
    end

    def fini?(valeur) = valeur.is_a?(Numeric) && valeur.real? && valeur.finite?

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :verifier_n, :verifier_stats, :verifier_stat, :verifier_facultatifs, :verifier_centiles,
                         :verifier_ajustement, :fini?, :verifier_classes
  end
end

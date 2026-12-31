# frozen_string_literal: true

require_relative 'unites'

module Claudel
  # Ce que vaut une rime ou un écho selon ses deux mots (réglages +penalite_mot+,
  # +penalite_compose+, +longueur_racine_min+), trois niveaux :
  # - le même mot ou un dérivé (Unites.identique_ou_derive? : « aimer »/« aimés »),
  #   une reprise plus qu'une rime : ×penalite_mot ;
  # - un mot et son composé (« raison »/« déraison », « porte »/« apporte ») :
  #   l'effet est voulu, mais il tient à la racine autant qu'au son :
  #   ×penalite_compose ;
  # - tout autre couple compte en entier (« raison »/« floraison »,
  #   « jour »/« toujours », « temps »/« printemps »).
  # @private
  module Racines
    # Préfixes reconnus, sans accents (« dé- », « pré- », « més- »). Une seule
    # lettre n'en est pas un : « prose » rime avec « rose » sans en venir.
    PREFIXES = %w[
      contre entre trans inter outre entr tres sous pour bien demi des dis res ren rem mal bon mes pre pro par
      per sur sou sub sus con com col cor for de re en em in im il ir me mi ef
    ].to_set.freeze

    # Longueurs de ces préfixes.
    LONGUEURS_PREFIXE = Range.new(*PREFIXES.map(&:size).minmax)

    # Où la racine commence au plus tard dans le composé : après le plus long
    # préfixe et son trait d'union (« contre-poison »).
    DEBUT_RACINE_MAX = LONGUEURS_PREFIXE.max + 1

    # « a » et « ra » se lient à la racine en doublant sa consonne
    # (« ap-porte », « rap-porte », « at-tendre »).
    PREFIXES_A_CONSONNE_DOUBLE = %w[a ra].freeze

    CONSONNE = /[b-df-hj-np-tv-xz]/

    module_function

    # @param cfg [Hash] penalite_mot, penalite_compose, longueur_racine_min
    # @return [Float] ce par quoi multiplier une paire de ces deux mots (voir l'en-tête)
    def facteur(mot1, mot2, cfg)
      return cfg[:penalite_mot] if Unites.identique_ou_derive?(mot1, mot2, cfg[:longueur_racine_min])

      compose?(mot1, mot2, cfg[:longueur_racine_min]) ? cfg[:penalite_compose] : 1.0
    end

    # @return [Boolean] l'un des deux mots est un composé de l'autre : le plus
    # long contient, après un préfixe (PREFIXES, ou « a », « ra » et une
    # consonne doublée), les +root_min+ premières lettres du plus court
    # (« armée »/« désarmée », « passé »/« surpassé », « livre »/« délivrant »,
    # « rosée »/« arrosée »), que le préfixe soit soudé ou suivi d'un trait
    # d'union (« jour »/« demi-jour », « bois »/« sous-bois »). Entre deux mots
    # lexicaux seulement : « mais » ne fait pas de « jamais » son composé.
    # L'élision initiale (« l’ », « d’ ») est ignorée (Unites.normaliser_mot).
    # La liste ne sait pas distinguer un composé d'une rencontre
    # (« vent »/« souvent », « main »/« demain »).
    def compose?(mot1, mot2, root_min)
      return false if mot1.nil? || mot2.nil? || Unites.mot_fonctionnel?(mot1) || Unites.mot_fonctionnel?(mot2)

      court = Unites.normaliser_mot(mot1)
      long = Unites.normaliser_mot(mot2)
      court, long = long, court if court.size > long.size
      court.size >= root_min && apres_prefixe?(long, court[0, root_min])
    end

    # +long+ porte +racine+ juste après un préfixe.
    def apres_prefixe?(long, racine)
      debut = long.index(racine, LONGUEURS_PREFIXE.min)
      debut = long.index(racine, debut + 1) while debut && debut <= DEBUT_RACINE_MAX && !prefixe?(long, debut)
      !debut.nil? && debut <= DEBUT_RACINE_MAX
    end

    # Les +taille+ premières lettres de +mot+ font un préfixe, sans compter le
    # trait d'union qui le finit (« demi- », « sous- »).
    def prefixe?(mot, taille)
      taille -= 1 if mot[taille - 1] == '-'
      PREFIXES.include?(mot[0, taille]) ||
        (mot[taille - 1] == mot[taille] && CONSONNE.match?(mot[taille]) &&
          PREFIXES_A_CONSONNE_DOUBLE.include?(mot[0, taille - 1]))
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :apres_prefixe?, :prefixe?
  end
end

# frozen_string_literal: true

require_relative '../unites'
require_relative '../insistance'
require_relative '../criteres'
require_relative 'echos'

module Claudel
  module Criteres
    # Assonances et allitérations : insistances locales (Claudel::Insistance,
    # voir insistance.rb) — un son, voyelle ou première consonne d'attaque, qui
    # revient plus souvent que prévu dans la fenêtre d'un vers. Chaque insistance
    # compte pour sa part de l'excédent de surprise de sa fenêtre,
    # × insistances[:valeur]. Un son isolé répété dans le poème ne compte pas.
    module Insistances
      NOM = :insistances

      DEFAUTS = {
        # valeur = poids d'un point de surprise (−log10) ; fenêtre = vers +
        # debord syllabes de chaque voisin, au moins fenetre_min ; t_min = surprise
        # minimale d'une insistance ; z0 = écarts-types de la loi nulle
        # retranchés ; poids d'occurrence 1 + poids_accent (accent) +
        # poids_initiale (début de mot) ; normes = fichier de normes (défaut
        # data/normes_sons.json) ; pas_min = longueur de vers (en syllabes)
        # sous laquelle la fenêtre ne compte qu'en partie (syllabes / pas_min) ;
        # entrelacs = surprise d'une suite dont les occurrences ne comptent
        # pas comme essais pour un autre son (Statistiques.meilleure_par_son) ;
        # poids_richesse = poids d'occurrence ajouté par partie de syllabe
        # partagée avec une autre occurrence (Insistance::Richesse : « deur »)
        insistances: { valeur: 4.0, debord: 3, fenetre_min: 20, pas_min: 8, t_min: 1.0, z0: 0.5,
                       entrelacs: 2.0, poids_richesse: 0.25,
                       poids_accent: 0.5, poids_initiale: 0.5, penalite_mot_fonctionnel: false, normes: nil },
        penalite_mot: 0.1, # même mot ou dérivé -> ×0.1
        longueur_racine_min: 4
      }.freeze

      class << self
        def cle = NOM

        # Un quart des échos, comme les échos libres (voir Echos).
        def poids_par_defaut(_regime = nil) = 0.5

        # @return [Float]
        def score_brut(poem, config = {})
          expliquer(poem, config).sum(&:total)
        end

        # Insistances du poème, en Repetition (type :phone, sans paires).
        # @return [Array<Repetition>]
        def expliquer(poem, config = {})
          cfg = Criteres.fusionner_reglages(DEFAUTS, config)
          valeur = cfg[:insistances][:valeur].to_f
          return [] unless valeur.positive?

          Insistance.du_poeme(poem, cfg[:insistances], ->(w1, w2) { facteur_mot(w1, w2, cfg) }).map do |g|
            Repetition.new(type: :phone, forme: g.forme, valeur: g.poids, occurrences: g.occurrences,
                           paires: [], total: g.total * valeur, insistance: g)
          end
        end

        # Pénalité de mot répété dans une insistance : un mot grammatical répété
        # (« qui… qui », « les… les ») garde tout son poids, sauf si
        # insistances.penalite_mot_fonctionnel — son retour fait partie du son du vers.
        # @private
        def facteur_mot(word1, word2, cfg)
          return 1.0 if !cfg[:insistances][:penalite_mot_fonctionnel] && Unites.mot_fonctionnel?(word2)
          return 1.0 unless Unites.identique_ou_derive?(word1, word2, cfg[:longueur_racine_min])

          cfg[:penalite_mot]
        end
      end
    end

    enregistrer(Insistances)
  end
end

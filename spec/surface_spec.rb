# frozen_string_literal: true

require 'spec_helper'

# Surface publique de claudel, épinglée. Une méthode de module publique est :
# - de l’API (+api+) : documentée dans le README, appelée par l’atelier ou par
#   les scripts livrés, ou protocole d’un critère (cle, poids_par_defaut,
#   score_brut, expliquer) que Claudel.score appelle sur chaque critère
#   enregistré ;
# - un outil (+labo+) : appelée par des scripts d’évaluation hors du gem ;
# - interne (+internes+) : elle doit rester appelable d’un module du gem à
#   l’autre, ou depuis les specs, mais la documentation la cache (@private).
# Tout le reste est privé (private_class_method en fin de module). Une
# méthode publique ajoutée fait échouer ce spec : la rendre privée, ou la
# ranger ici en connaissance de cause.
surface = {
  Claudel => {
    api: %i[analyser lancer score]
  },
  Claudel::CLI => {
    internes: %i[analyser_arguments lancer]
  },
  Claudel::Portee => {
    api: %i[verifier]
  },
  Claudel::Reglages => {
    api: %i[par_defaut verifier]
  },
  Claudel::Calibration => {
    api: %i[ajuster charger reference],
    internes: %i[rang_centile reglages_de]
  },
  Claudel::AjustementLongueur => {
    internes: %i[ajuster densite]
  },
  Claudel::FormeCalibration => {
    internes: %i[verifier]
  },
  Claudel::Criteres => {
    api: %i[[] enregistrer fusionner_reglages tous],
    internes: %i[cle_actuelle renommer_cles]
  },
  Claudel::Criteres::Rimes => {
    api: %i[cle expliquer poids_par_defaut score_brut],
    internes: %i[occurrences_positionnelles proximite_vers]
  },
  Claudel::Criteres::Echos => {
    api: %i[cle expliquer poids_par_defaut score_brut],
    internes: %i[occurrences proximite]
  },
  Claudel::Criteres::Insistances => {
    api: %i[cle expliquer poids_par_defaut score_brut],
    internes: %i[facteur_mot]
  },
  Claudel::Criteres::MotifsRythmiques => {
    api: %i[cle expliquer poids_par_defaut score_brut],
    labo: %i[recurrence scores_vers]
  },
  Claudel::Phonemes => {
    api: %i[de_syllabe de_syllabes nombre voyelle?]
  },
  Claudel::Unites => {
    api: %i[mot_fonctionnel?],
    internes: %i[debuts_mots echange_autour_voyelle extraire identique_ou_derive? inversion_prolongee
                 lectures_inversion normaliser_mot occurrences table_mots unite_inversion
                 unites_du_son]
  },
  Claudel::Parallele => {
    api: %i[coeurs map],
    internes: %i[lancer]
  },
  Claudel::Insistance => {
    internes: %i[cas_de du_poeme emplacements forme_mot lettre_isolee? meme_mot? mots_fonctionnels? normes
                 position? sons_de]
  },
  Claudel::Insistance::Normes => {
    api: %i[comptes construire_depuis_comptes reglages_de],
    internes: %i[charger construire table_nulle]
  },
  Claudel::Racines => {
    internes: %i[compose? facteur]
  },
  Claudel::Chaines => {
    internes: %i[plus_forts_liens saturer saturer_par_niveau]
  },
  Claudel::PartiesMots => {
    internes: %i[du_vers noter debut_forme meme_forme?]
  },
  Claudel::NiveauxMots => {
    internes: %i[du_vers paires]
  },
  Claudel::MotOuNom => {
    internes: %i[jetons nom? parmi?]
  },
  Claudel::MotOuNom::Tout => {
    internes: %i[nom?]
  },
  Claudel::Rime => {
    internes: %i[debuts_syllabes forme suffixe_commun voyelle_finale]
  },
  Claudel::Positions => {
    internes: %i[classes]
  },
  Claudel::Inversions => {
    internes: %i[du_poeme]
  },
  Claudel::Insistance::Richesse => {
    internes: %i[de toutes]
  },
  Claudel::Insistance::Selection => {
    internes: %i[fusionner glouton]
  },
  Claudel::Insistance::Statistiques => {
    internes: %i[meilleure_par_son occupees surprise]
  }
}.freeze
# ce que Struct.new définit sur la classe (Calibration)
automatiques = %i[new [] members keyword_init? inspect].freeze

RSpec.describe 'surface publique' do
  surface.each do |mod, rangs|
    it "#{mod.name} : #{rangs.values.sum(&:size)} méthodes de module publiques, pas une de plus" do
      publiques = mod.singleton_methods(false)
      publiques -= automatiques if mod.is_a?(Class) && mod < Struct
      expect(publiques.sort).to eq(rangs.values.flatten.sort)
    end
  end

  it 'l’API répond, et une méthode interne privée ne répond plus de l’extérieur' do
    expect(Claudel).to respond_to(:analyser, :score, :lancer)
    expect(Claudel::Calibration).to respond_to(:ajuster, :charger, :reference)
    expect(Claudel::Criteres.tous.map(&:cle)).to eq(%i[rimes echos insistances motifs_rythmiques])
    expect(Claudel::Criteres.tous).to all(respond_to(:cle, :poids_par_defaut, :score_brut, :expliquer))
    expect(Claudel).not_to respond_to(:combiner)
    expect { Claudel::Calibration.quantile([1.0, 2.0], 0.5) }.to raise_error(NoMethodError, /private method/)
  end
end

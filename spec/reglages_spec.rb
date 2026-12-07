# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Claudel::Reglages do
  def refuse(config, message)
    expect { described_class.verifier(config) }.to raise_error(Claudel::ReglageInvalide, message)
  end

  it 'accepte les réglages par défaut de chaque critère, et rend la config telle quelle' do
    expect(described_class.verifier({})).to eq({})
    expect(described_class.verifier(described_class.par_defaut)).to eq(described_class.par_defaut)
    Claudel::Criteres.tous.each { |c| expect { described_class.verifier(c::DEFAUTS) }.not_to raise_error }
  end

  it 'accepte poids, calibration, sous-réglages partiels, entiers pour flottants' do
    config = { poids_criteres: { rimes: 2, echos: 0.0 }, calibration: Claudel::Calibration.reference,
               poids_positions: { groupe: 0.3 }, insistances: { debord: 4, normes: '/tmp/normes.json' },
               proximite_lambda: 60, ignorer_syllabes_fonctionnelles: false }
    expect { described_class.verifier(config) }.not_to raise_error
    expect { described_class.verifier(calibration: nil) }.not_to raise_error
  end

  it 'refuse un réglage inconnu, en nommant ceux qui existent' do
    refuse({ proximite_lambdaa: 60 }, /réglage inconnu : proximite_lambdaa \(connus : .*proximite_lambda/)
    refuse({ insistances: { debor: 4 } }, /réglage inconnu : insistances\.debor \(connus : valeur, debord/)
    refuse({ 'proximite_lambda' => 60 }, /réglage inconnu : proximite_lambda ; les clés sont des symboles/)
  end

  it 'refuse une valeur d’un autre genre que le défaut' do
    refuse({ proximite_lambda: 'soixante' }, /réglage proximite_lambda : attendu un nombre, reçu "soixante"/)
    refuse({ penalite_mot: false }, /réglage penalite_mot : attendu un nombre, reçu false/)
    refuse({ phones_min: nil }, /réglage phones_min : attendu un nombre, reçu nil/)
    refuse({ proximite_a: Float::NAN }, /réglage proximite_a : attendu un nombre/)
    refuse({ ignorer_syllabes_fonctionnelles: 1 }, /attendu true ou false, reçu 1/)
    refuse({ poids_positions: 0.5 }, /réglage poids_positions : attendu un Hash de sous-réglages, reçu 0.5/)
    refuse({ insistances: { normes: 3 } }, /réglage insistances\.normes : attendu un chemin de fichier/)
    refuse([], /réglages : attendu un Hash, reçu un objet Array/)
  end

  it 'laisse nil désactiver les seuls réglages que leur critère déclare (DESACTIVABLES)' do
    expect { described_class.verifier(lambda_rime: nil, valeur_rime_pauvre: nil, pas_min: nil) }.not_to raise_error
    refuse({ insistances: { pas_min: nil } }, /réglage insistances\.pas_min : attendu un nombre, reçu nil/)
    refuse({ lambda_rime: 'non' }, /réglage lambda_rime : attendu un nombre \(nil le désactive\), reçu "non"/)
  end

  it 'refuse un critère inconnu ou un poids négatif dans poids_criteres' do
    refuse({ poids_criteres: { rime: 2.0 } }, /critère inconnu dans poids_criteres : :rime \(critères : rimes, echos/)
    refuse({ poids_criteres: { rimes: -1 } },
           /réglage poids_criteres\.rimes : attendu un nombre positif ou nul, reçu -1/)
    refuse({ poids_criteres: 2.0 }, /réglage poids_criteres : attendu un Hash \{ critère => poids \}/)
  end

  it 'refuse autre chose qu’une Calibration, sans citer l’objet entier' do
    refuse({ calibration: { 'stats' => {} } },
           /réglage calibration : attendu une Claudel::Calibration .*, reçu un objet Hash\z/)
  end

  it 'nil ainsi permis donne un score, sans erreur' do
    vers = ['la substance de mort', 'la mort du substance']
    expect(Claudel.score(vers, config: { lambda_rime: nil, valeur_rime_pauvre: nil, pas_min: nil }).score).to be >= 0
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Claudel::MotOuNom do
  # Le mot que la règle lit, entre crochets.
  def nom?(vers)
    mots = described_class.jetons(vers.delete('[]'))
    cible = vers[/\[(.+)\]/, 1]
    avant = described_class.jetons(vers[/\A[^\[]*/]).size
    raise "jeton introuvable : #{vers}" unless mots[avant] == cible

    described_class.nom?(mots, avant)
  end

  noms = ['Il écoute ses [pas] dans la nuit', 'Marcher à [pas] lents', 'Il avance [pas] à pas',
          'Le lourd [pas] du bœuf',
          'La couronne d’[or] du roi', 'Un ciel d’azur et d’[or]', 'Il écrit des [vers] le soir', 'Un roman en [vers]',
          'Le [son] du cor', 'Sans [son] ni lumière', 'Il ne reste [rien]', 'Il ne veut pas du [tout]',
          '[Tout] est à nous', 'Il sait [tout]', 'Il a [tout] perdu', '[Tout] le ravit', 'Le [tout] est de partir']
  grammaticaux = ['Il ne vient [pas] ce soir', 'Pour ne les [pas] voir', 'N’en [pas] parler', 'Il marche [vers] la mer',
                  'Va-t’en [vers] la mer', '[Son] ombre est là', 'L’autre [son] manteau', '[Or] le roi parla',
                  '[Tout] le jour', '[Tout] petit', 'Un [tout] petit enfant', '[Tout] à coup', 'Voici [tout] mon cœur']

  noms.each { |vers| it("lit un nom ou un pronom : #{vers}") { expect(nom?(vers)).to be(true) } }
  grammaticaux.each { |vers| it("lit un mot grammatical : #{vers}") { expect(nom?(vers)).to be(false) } }
end

RSpec.describe Claudel::NiveauxMots do
  def niveaux(mots, classes = {}, **config)
    cfg = { niveaux_mots: described_class::DEFAUTS, ignorer_syllabes_fonctionnelles: false }.merge(config)
    table = described_class.du_vers(fake_analysis(mots.map { 'la' }, mots), classes, cfg)
    mots.each_index.map { |i| table[i] }
  end

  it 'vaut 1 pour un mot plein, 0,7 pour « pas », « tous », « toutes », 0,2 pour les autres mots grammaticaux' do
    expect(niveaux(%w[miroir pas tous toutes la dans])).to eq([1.0, 0.7, 0.7, 0.7, 0.2, 0.2])
  end

  it 'suit chaque occurrence d’un même mot (« ses pas ne vont pas »)' do
    expect(niveaux(%w[ses pas ne vont pas])).to eq([0.2, 1.0, 0.2, 1.0, 0.7])
  end

  it 'compte en plein la fin de vers, sauf « pas » de la négation' do
    expect(niveaux(%w[tout comme], { 1 => :fin_de_vers }).last).to eq(1.0)
    expect(niveaux(%w[ne viens pas], { 2 => :fin_de_vers }).last).to eq(0.7)
    expect(niveaux(%w[compte ses pas], { 2 => :fin_de_vers }).last).to eq(1.0)
  end

  it 'ignore ces mots hors de la fin de vers avec ignorer_syllabes_fonctionnelles' do
    ignorer = { ignorer_syllabes_fonctionnelles: true }
    expect(niveaux(%w[ses pas], **ignorer)).to eq([0.0, 0.0])
    expect(niveaux(%w[ne viens pas], { 2 => :fin_de_vers }, **ignorer).last).to eq(1.0)
  end
end

RSpec.describe Claudel::Chaines do
  occurrence = Struct.new(:debut)

  it 'sature un écho plein sans compter les échos faibles qui l’entourent' do
    occ = [0, 10, 20, 30].map { |d| occurrence.new(d) }
    paires = [1.0, 0.2, 1.0].each_with_index.map do |n, i|
      { premiere: occ[i], seconde: occ[i + 1], niveau: n, distance: 10, contribution: n }
    end
    saturees = described_class.saturer_par_niveau(paires, saturation: 1.0, proximite_lambda: 40.0)
    expect(saturees.map { |p| p[:saturation] }).to eq([1.0, 0.5, 0.5])
  end
end

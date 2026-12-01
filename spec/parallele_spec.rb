# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

RSpec.describe Claudel::Parallele do
  it 'rend les résultats dans l’ordre des éléments, quel que soit le nombre de processus' do
    items = (1..23).to_a
    [1, 2, 4, 30].each do |jobs|
      expect(described_class.map(items, jobs: jobs) { |i| [i, Process.pid] }.map(&:first)).to eq(items)
    end
  end

  it 'calcule dans d’autres processus quand jobs > 1, en série sinon' do
    expect(described_class.map([1, 2], jobs: 2) { Process.pid }).not_to include(Process.pid)
    expect(described_class.map([1, 2], jobs: 1) { Process.pid }).to all(eq(Process.pid))
  end

  it 'fait échouer l’ensemble si un processus échoue' do
    expect { described_class.map([1, 2, 3], jobs: 3) { |i| raise 'boum' if i == 2 } }
      .to raise_error(/processus de calcul a échoué/).and output(/boum/).to_stderr_from_any_process
  end
end

RSpec.describe Claudel::CacheAnalyses do
  let(:vers) { ['Les sanglots longs', 'Des violons'] }

  it 'relit une analyse déjà faite, identique à Claudel.analyser' do
    Dir.mktmpdir do |dir|
      cache = described_class.new(dir)
      premiere = cache.analyser(vers)
      expect(Dir[File.join(dir, '*.marshal')].size).to eq(1)
      expect(Claudel).not_to receive(:analyser)
      relue = cache.analyser(vers)
      expect(relue.map(&:syllabes)).to eq(premiere.map(&:syllabes))
      expect(relue.map(&:accents)).to eq(premiere.map(&:accents))
    end
  end

  it 'distingue les vers, le mode et le registre' do
    Dir.mktmpdir do |dir|
      cache = described_class.new(dir)
      cache.analyser(vers)
      cache.analyser(vers.reverse)
      cache.analyser(vers, mode: :contemporain)
      cache.analyser(vers, registre: :parle)
      expect(Dir[File.join(dir, '*.marshal')].size).to eq(4)
    end
  end
end

RSpec.describe Claudel::Insistance::Normes do
  it 'donne les mêmes fréquences depuis les comptes des poèmes que depuis les analyses' do
    corpora = [[['Les sanglots longs', 'Des violons'], ['Pour qui sont ces serpents']],
               [['De l’automne', 'Blessent mon cœur']]].map { |c| c.map { |l| Claudel.analyser(l) } }
    comptes = corpora.map { |c| c.map { |p| described_class.comptes(p) } }
    direct = described_class.construire(corpora, t_min: 1.0)
    expect(described_class.construire_depuis_comptes(comptes, t_min: 1.0)).to eq(direct)
    expect(direct[:voyelle].values.sum).to be_within(1e-5).of(1.0)
  end
end

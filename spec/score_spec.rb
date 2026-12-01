# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Claudel do
  let(:poem) { [fake_analysis(%w[la bɛl], %w[pa bel]), fake_analysis(%w[la bɛl], %w[pa bel])] }

  it 'calcule un score global pondéré, normalisé par le nombre de phones' do
    result = described_class.score(poem)
    expect(result.vers).to eq(2)
    expect(result.total_phones).to eq(10)
    expect(result.criteres.keys).to contain_exactly(:rimes, :echos, :insistances, :patterns_rythmiques)
    expected = result.criteres.values.sum { |c| c[:poids] * c[:densite] } /
               result.criteres.values.sum { |c| c[:poids] }
    expect(result.score).to be_within(1e-9).of(expected)
    expect(result.score).to be >= 0.0
  end

  describe 'poids par défaut selon le régime du poème' do
    def poids(regime, config = {})
      poeme = Array.new(2) { fake_analysis(%w[la bɛl], %w[pa bel], regime: regime) }
      described_class.score(poeme, config: config).criteres.transform_values { _1[:poids] }
    end

    it 'vers classique (ou inconnu) : rimes 1.0, échos 0.5' do
      attendu = { rimes: 1.0, echos: 0.5, insistances: 0.5, patterns_rythmiques: 1.0 }
      expect(poids(:classique)).to eq(attendu)
      expect(poids(nil)).to eq(attendu)
    end

    it 'vers contemporain : rimes 0.5, échos 1.0 (les autres inchangés)' do
      expect(poids(:contemporain)).to eq(rimes: 0.5, echos: 1.0, insistances: 0.5, patterns_rythmiques: 1.0)
    end

    it 'un poids donné en config l’emporte sur le défaut du régime' do
      expect(poids(:contemporain, poids_criteres: { rimes: 2.0 })[:rimes]).to eq(2.0)
    end
  end

  it 'respecte les poids passés en config (poids 0 -> critère exclu)' do
    config = { poids_criteres: { rimes: 0.0, echos: 0.0, insistances: 0.0, patterns_rythmiques: 0.0 } }
    expect(described_class.score(poem, config: config).score).to eq(0.0)
    only_rimes = { poids_criteres: { echos: 0.0, insistances: 0.0, patterns_rythmiques: 0.0 } }
    result = described_class.score(poem, config: only_rimes)
    expect(result.score).to be_within(1e-9).of(result.criteres[:rimes][:densite])
  end

  it 'accepte des vers (String) et les scansionne' do
    result = described_class.score(['la substance de mort s additionne au vécu'], mode: :contemporain)
    expect(result.vers).to eq(1)
    expect(result.total_phones).to be_positive
    expect(result.score).to be_positive
  end

  it 'transporte les répétitions détaillées dans le résultat (pas de double calcul côté CLI)' do
    result = described_class.score(poem)
    reps = result.criteres[:echos][:repetitions]
    expect(reps.sum(&:total)).to be_within(1e-9).of(result.criteres[:echos][:brut])
    expect(result.criteres[:patterns_rythmiques][:repetitions]).to be_nil # pas d'expliquer
  end
end

RSpec.describe 'expliquer (rapport détaillé des répétitions)' do
  let(:poem) { [fake_analysis(%w[ʁɛʃ ʃɛʁ], %w[pa bel])] }

  it 'Echos.expliquer : total == score_brut, trié par total décroissant' do
    poem = [fake_analysis(%w[ʁɛʃ ko ʃɛʁ ʁɛʃ mi lu ko], %w[rêche ko chair crèche mi lu ko])]
    reps = Claudel::Criteres::Echos.expliquer(poem)
    expect(reps.sum(&:total)).to be_within(1e-9).of(Claudel::Criteres::Echos.score_brut(poem))
    expect(reps.map(&:total)).to eq(reps.map(&:total).sort.reverse)
    expect(reps.map(&:type)).to include(:syllabe, :inversee)
  end

  it 'Echos.expliquer : ex aequo départagés par type puis forme (ordre stable)' do
    tied = [fake_analysis(%w[ba di ba di lu], %w[xx yy zz ww lu])] # ba et di : même distance -> même total
    reps = Claudel::Criteres::Echos.expliquer(tied)
    expect(reps.map(&:total).uniq.size).to eq(1)
    expect(reps.map(&:forme)).to eq(%w[ba di])
  end

  it 'Rimes.expliquer : paires avec classe de position et poids retenu' do
    rhyme_poem = [fake_analysis(%w[la bɛl], %w[pa bel]), fake_analysis(%w[ʁɛ bɛl], %w[ʁo bel])]
    reps = Claudel::Criteres::Rimes.expliquer(rhyme_poem)
    expect(reps.size).to eq(1)
    expect(reps.first.forme).to eq('ɛl')
    expect(reps.first.total).to be_within(0.001).of(3.0)
    expect(reps.first.paires.first[:poids]).to eq(1.0)
    expect(reps.first.occurrences.map(&:classe)).to eq(%i[fin_de_vers fin_de_vers])
  end
end

samples_dir = File.expand_path('../../../lab/corpus/samples', __dir__) # poems/ruby/lab/corpus/samples (hors dépôt)

RSpec.describe 'échantillons poems/ruby/lab/corpus/samples', if: File.directory?(samples_dir) do
  define_method(:sample_score) do |name|
    lines = File.readlines(File.join(samples_dir, name), chomp: true).map(&:strip).reject(&:empty?)
    Claudel.score(lines)
  end

  it 'dioptre4.txt est plus dense que 2008-11-13-personal-data.txt, surtout en rimes' do
    dioptre = sample_score('dioptre4.txt')
    personal = sample_score('2008-11-13-personal-data.txt')
    expect(dioptre.score).to be > personal.score
    expect(dioptre.criteres[:rimes][:brut]).to be > personal.criteres[:rimes][:brut]
  end
end

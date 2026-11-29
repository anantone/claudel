# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Claudel::Grappes do
  let(:cfg) { Claudel::Criteria::RepetitionGenerale::DEFAULTS[:grappes] }
  let(:factor) { ->(a, b) { a == b ? 0.1 : 1.0 } }

  def grappes(lines)
    described_class.of(Claudel.analyze(lines), cfg, factor)
  end

  it 'trouve l’allitération en /s/ de Racine' do
    g = grappes(['Pour qui sont ces serpents qui sifflent sur vos têtes ?'])
    s = g.find { |x| x.form == 's' }
    expect(s).not_to be_nil
    expect(s.slot).to eq(:consonne)
    expect(s.occurrences.map(&:word)).to eq(%w[sont ces serpents sifflent sur])
    expect(s.total).to be > 0
  end

  it 'retient Verlaine en combinant assonance et allitération dans la fenêtre' do
    g = grappes(['Les sanglots longs', 'Des violons', 'De l’automne', 'Blessent mon cœur', 'D’une langueur',
                 'Monotone.'])
    expect(g.map(&:slot).uniq).to contain_exactly(:voyelle, :consonne)
    expect(g.sum(&:total)).to be > 0
  end

  it 'ne compte pas les e caducs comme positions (« alouet-tes », mais « le » oui)' do
    poem = [fake_analysis(%w[le za lwɛ tə lɛs tə], %w[les les alouettes alouettes lestes lestes])]
    slots = described_class.slots(poem)
    expect(slots.map(&:v)).to eq(%w[e a ɛ ɛ])
    expect(slots.map(&:word)).to eq(%w[les les alouettes lestes])
  end

  it 'ne trouve rien dans des phrases ordinaires' do
    expect(grappes(['La table est mise dans la cuisine claire',
                    'et le chat dort près de la fenêtre ouverte'])).to be_empty
    expect(grappes(['Nous avons acheté du pain et des légumes au marché',
                    'puis nous sommes rentrés déjeuner chez ma sœur'])).to be_empty
  end

  it 'ignore un son réparti sur tout le poème sans rapprochement' do
    poem = Array.new(12) { |i| fake_analysis(i % 3 == 0 ? %w[sa bo ku di] : %w[ma bo ku di], %w[w x y z]) }
    expect(described_class.of(poem, cfg, factor).map(&:form)).not_to include('s')
  end

  it 'rend 0 grappe pour un poème de moins de 3 syllabes' do
    expect(described_class.of([fake_analysis(%w[si si], %w[a b])], cfg, factor)).to be_empty
  end

  it 'pèse moins une grappe faite du même mot répété' do
    distinct = described_class.of([fake_analysis(%w[si si si ba du], %w[sic six sir ba du])], cfg, factor)
    same = described_class.of([fake_analysis(%w[si si si ba du], %w[si si si ba du])], cfg, factor)
    w_distinct = distinct.find { |g| g.form == 's' }.weight
    w_same = same.find { |g| g.form == 's' }&.weight.to_f
    expect(w_same).to be < w_distinct
  end

  it 'attend plus de surprise du hasard dans une fenêtre plus longue (loi nulle)' do
    null = described_class.norms(cfg)[:null]
    expect(null[16][0]).to be > null[8][0]
    expect(null[8][0]).to be > null[4][0]
  end

  describe 'pénalité de mot répété dans une grappe (critère 1)' do
    let(:criterion) { Claudel::Criteria::RepetitionGenerale }
    let(:racine) { Claudel.analyze(['Pour qui sont ces serpents qui sifflent sur vos têtes ?']) }

    def i_cluster(cfg)
      criterion.send(:grappes, racine, cfg).find { |r| r.form == 'i' }
    end

    it 'ne pénalise pas un mot grammatical répété (« qui … qui »)' do
      cfg = criterion::DEFAULTS
      penalized = cfg.merge(grappes: cfg[:grappes].merge(function_word_penalty: true))
      expect(criterion.send(:grappe_word_factor, 'qui', 'qui', cfg)).to eq(1.0)
      expect(criterion.send(:grappe_word_factor, 'serpents', 'serpents', cfg)).to eq(0.1)
      expect(criterion.send(:grappe_word_factor, 'qui', 'qui', penalized)).to eq(0.1)
      expect(i_cluster(cfg).total).to be > i_cluster(penalized).total
    end
  end
end

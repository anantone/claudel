# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Claudel::Insistance do
  let(:cfg) { Claudel::Criteres::Insistances::DEFAUTS[:insistances] }
  let(:factor) { ->(a, b) { a == b ? 0.1 : 1.0 } }

  def insistances(lines)
    described_class.du_poeme(Claudel.analyser(lines), cfg, factor)
  end

  it 'trouve l’allitération en /s/ de Racine' do
    g = insistances(['Pour qui sont ces serpents qui sifflent sur vos têtes ?'])
    s = g.find { |x| x.forme == 's' }
    expect(s).not_to be_nil
    expect(s.emplacement).to eq(:consonne)
    expect(s.occurrences.map(&:mot)).to eq(%w[sont ces serpents sifflent sur])
    expect(s.total).to be > 0
  end

  it 'retient Verlaine en combinant assonance et allitération dans la fenêtre' do
    g = insistances(['Les sanglots longs', 'Des violons', 'De l’automne', 'Blessent mon cœur', 'D’une langueur',
                     'Monotone.'])
    expect(g.map(&:emplacement).uniq).to contain_exactly(:voyelle, :consonne)
    expect(g.sum(&:total)).to be > 0
  end

  it 'ne compte pas les e caducs comme positions (« alouet-tes », mais « le » oui)' do
    poem = [analysis_words(%w[le za lwɛ tə lɛs tə], [['les', 0, 1], ['alouettes', 1, 3], ['lestes', 4, 5]])]
    slots = described_class.emplacements(poem)
    expect(slots.map(&:v)).to eq(%w[e a ɛ ɛ])
    expect(slots.map(&:mot)).to eq(%w[les alouettes alouettes lestes]) # « za » : liaison, à « alouettes »
  end

  it 'ne trouve rien dans des phrases ordinaires' do
    expect(insistances(['La table est mise dans la cuisine claire',
                        'et le chat dort près de la fenêtre ouverte'])).to be_empty
    expect(insistances(['Nous avons acheté du pain et des légumes au marché',
                        'puis nous sommes rentrés déjeuner chez ma sœur'])).to be_empty
  end

  it 'ignore un son réparti sur tout le poème sans rapprochement' do
    poem = Array.new(12) { |i| fake_analysis(i % 3 == 0 ? %w[sa bo ku di] : %w[ma bo ku di], %w[w x y z]) }
    expect(described_class.du_poeme(poem, cfg, factor).map(&:forme)).not_to include('s')
  end

  it 'rend 0 insistance pour un poème de moins de 3 syllabes' do
    expect(described_class.du_poeme([fake_analysis(%w[si si], %w[a b])], cfg, factor)).to be_empty
  end

  it 'pèse moins une insistance faite du même mot répété' do
    distinct = described_class.du_poeme([fake_analysis(%w[si si si ba du], %w[sic six sir ba du])], cfg, factor)
    same = described_class.du_poeme([fake_analysis(%w[si si si ba du], %w[si si si ba du])], cfg, factor)
    w_distinct = distinct.find { |g| g.forme == 's' }.poids
    w_same = same.find { |g| g.forme == 's' }&.poids.to_f
    expect(w_same).to be < w_distinct
  end

  it 'fond deux insistances d’un même son qui se chevauchent d’une fenêtre à l’autre (dioptre4, /l/)' do
    g = insistances(['étrangères à ton nom, miroir', 'les alouettes lestes qui mélangent',
                     'dans l’œil l’ombre et le soleil', 'vide truffé d’or en ta chair absente'])
    l = g.select { |x| x.forme == 'l' }
    expect(l.size).to eq(1)
    expect(l.first.occurrences.map(&:mot)).to include('les', 'mélangent', 'l’ombre', 'soleil')
  end

  it 'attend plus de surprise du hasard dans une fenêtre plus longue (loi nulle)' do
    null = described_class.normes(cfg)[:null]
    expect(null[16][0]).to be > null[8][0]
    expect(null[8][0]).to be > null[4][0]
  end

  describe 'pénalité de mot répété dans une insistance (critère :insistances)' do
    let(:criterion) { Claudel::Criteres::Insistances }
    let(:racine) { Claudel.analyser(['Pour qui sont ces serpents qui sifflent sur vos têtes ?']) }

    def i_cluster(cfg)
      criterion.expliquer(racine, cfg).find { |r| r.forme == 'i' }
    end

    it 'ne pénalise pas un mot grammatical répété (« qui … qui »)' do
      cfg = criterion::DEFAUTS
      penalized = cfg.merge(insistances: cfg[:insistances].merge(penalite_mot_fonctionnel: true))
      expect(criterion.facteur_mot('qui', 'qui', cfg)).to eq(1.0)
      expect(criterion.facteur_mot('serpents', 'serpents', cfg)).to eq(0.1)
      expect(criterion.facteur_mot('qui', 'qui', penalized)).to eq(0.1)
      expect(i_cluster(cfg).total).to be > i_cluster(penalized).total
    end
  end
end

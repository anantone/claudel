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

  it 'garde la consonne d’un e caduc, pas sa voyelle (« alouet-tes », « le » entier)' do
    poem = [analysis_words(%w[le za lwɛ tə lɛs tə], [['les', 0, 1], ['alouettes', 1, 3], ['lestes', 4, 5]])]
    slots = described_class.emplacements(poem)
    expect(slots.map(&:v)).to eq(['e', 'a', 'ɛ', nil, 'ɛ', nil])
    expect(slots.map { |e| e.consonnes.keys }).to eq([%w[l], %w[z], %w[l], %w[t], %w[l], %w[t]]) # pas le /w/ de « lwɛ »
    expect(slots.map(&:mot)).to eq(%w[les alouettes alouettes alouettes lestes lestes]) # « za » : liaison
  end

  it 'ne pénalise pas deux syllabes d’un même mot comme un mot répété (« traîtres »)' do
    lines = ['Si mystérieux', 'De tes traîtres yeux,', 'Brillant à travers leurs larmes.']
    t = described_class.du_poeme(Claudel.analyser(lines), cfg, factor).find { |x| x.forme == 't' }
    expect(t.occurrences.map(&:mot).count('traîtres')).to eq(2)
    expect(t.poids).to be > 0.9
  end

  it 'étend l’allitération en /t/ par la liaison (« brillant‿à travers »), pas sans elle' do
    lines = ['Mon enfant, ma sœur,', 'Songe à la douceur', 'D’aller là-bas vivre ensemble !', 'Aimer à loisir,',
             'Aimer et mourir', 'Au pays qui te ressemble !', 'Les soleils mouillés', 'De ces ciels brouillés',
             'Pour mon esprit ont les charmes', 'Si mystérieux', 'De tes traîtres yeux,',
             'Brillant à travers leurs larmes.']
    t_de = lambda do |transcriptions|
      described_class.du_poeme(Claudel.analyser(lines, transcriptions: transcriptions), cfg, factor)
                     .find { |x| x.forme == 't' }
    end
    # scansion 5 fait la liaison en -ant ; la lecture imposée la retire
    sans = t_de.call({ 11 => 'bʁi-ˈjɑ̃ | a-tʁa-vɛʁ-lœʁ-ˈlaʁm' })
    avec = t_de.call({})
    expect(sans.occurrences.map(&:mot)).not_to include('à')
    expect(avec.occurrences.map(&:mot)).to include('tes', 'traîtres', 'à', 'travers')
    expect(avec.total).to be > sans.total
    imposee = t_de.call({ 11 => 'bʁi-jɑ̃-ˈta | tʁa-vɛʁ-lœʁ-ˈlaʁm' })
    expect(imposee.occurrences.map(&:mot)).to include('à', 'travers')
  end

  it 'ne compte pas les lettres isolées comme positions (« j j j »), mais « a », « à », « y » oui' do
    poem = [fake_analysis(%w[ʒi ʒi ʒi a i], %w[j j j à y])]
    expect(described_class.emplacements(poem).map(&:mot)).to eq(%w[à y])
    expect(described_class.lettre_isolee?('t')).to be(true)
    expect(described_class.lettre_isolee?('ô')).to be(false)
    expect(described_class.lettre_isolee?('l’')).to be(false)
  end

  it 'ne trouve rien, ou presque, dans des phrases ordinaires' do
    expect(insistances(['La table est mise dans la cuisine claire',
                        'et le chat dort près de la fenêtre ouverte'])).to be_empty
    # trois liaisons en /z/ (« nous‿avons‿acheté », « légumes‿au ») et « acheté
    # et des légumes » : un peu, face à une norme de poèmes ; bien moins que
    # Racine (2.1 ; le rapport est de 0.58 environ, à 0.03 près selon le
    # tirage de la loi nulle). Une norme de prose ordinaire serait plus juste
    # (à faire).
    racine = insistances(['Pour qui sont ces serpents qui sifflent sur vos têtes ?']).sum(&:total)
    prose = insistances(['Nous avons acheté du pain et des légumes au marché',
                         'puis nous sommes rentrés déjeuner chez ma sœur']).sum(&:total)
    expect(prose).to be < 0.7 * racine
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

  it 'fond deux insistances d’un même son qui se chevauchent d’une fenêtre à l’autre' do
    stats = Claudel::Insistance::Statistiques
    a = { snd: 'l', idx: [0, 2, 4, 6], s: stats.surprise(7, 4, 0.1), p: 0.1, etendue: 7, fenetre: 0 }
    b = { snd: 'l', idx: [4, 6, 8, 10], s: stats.surprise(7, 4, 0.1), p: 0.1, etendue: 7, fenetre: 1 }
    retenues = Claudel::Insistance::Selection.glouton([a, b])
    expect(retenues.size).to eq(1)
    expect(retenues.first[:idx]).to eq([0, 2, 4, 6, 8, 10])
    expect(retenues.first[:s]).to eq(stats.surprise(11, 6, 0.1))
  end

  it 'compte les allitérations entrelacées sans qu’elles se diluent (« les alouettes lestes »)' do
    stats = Claudel::Insistance::Statistiques
    seq = %w[l t l t l t l t] + Array.new(8, 'x')
    prob = ->(_snd) { 0.1 }
    dilue = stats.meilleure_par_son(seq, prob, 1.0).to_h { |c| [c[:snd], c[:s]] }
    entrelace = stats.meilleure_par_son(seq, prob, 1.0, 2.0).to_h { |c| [c[:snd], c[:s]] }
    expect(entrelace['l']).to be > dilue['l']
    expect(entrelace['t']).to be > dilue['t']
    expect(entrelace['l']).to eq(stats.surprise(4, 4, 0.1)) # les /t/ ne comptent pas comme essais
  end

  dioptre4 = File.expand_path('../../../lab/corpus/personnel/samples/dioptre4.txt', __dir__) # lab, hors du gem
  it 'compte le /l/ de dioptre4 même si le /l/ revient dans tout le poème (sa signature)',
     if: File.exist?(dioptre4) do
    lines = File.readlines(dioptre4, chomp: true).reject { |l| l.strip.empty? }
    l = insistances(lines).find { |x| x.forme == 'l' && x.occurrences.map(&:mot).include?('alouettes') }
    expect(l.occurrences.map(&:mot)).to include('alouettes', 'lestes', 'l’ombre', 'soleil')
    expect(l.total).to be > 0.3
  end

  it 'compte les consonnes de toute l’attaque (« vesprée ») : le /p/ de Ronsard' do
    lines = ['Mignonne, allons voir si la rose', 'Qui ce matin avait déclose', 'Sa robe de pourpre au soleil,',
             'A point perdu cette vesprée', 'Les plis de sa robe pourprée,', 'Et son teint au vôtre pareil.']
    p = insistances(lines).find { |x| x.forme == 'p' }
    expect(p.occurrences.map(&:mot)).to eq(%w[pourpre point perdu vesprée plis pourprée pourprée])
  end

  it 'étend la fenêtre sur plusieurs vers courts et pèse plus les occurrences riches (« odeurs / splendeur »)' do
    lines = ['Les plus rares fleurs', 'Mêlant leurs odeurs', 'Aux vagues senteurs de l’ambre,', 'Les riches plafonds,',
             'Les miroirs profonds,', 'La splendeur orientale,']
    eur = insistances(lines).find { |x| x.forme == 'œ' }
    expect(eur.occurrences.map(&:mot)).to eq(%w[fleurs leurs odeurs senteurs splendeur])
    pauvre = described_class.du_poeme(Claudel.analyser(lines), cfg.merge(poids_richesse: 0.0), factor)
                            .find { |x| x.forme == 'œ' }
    expect(eur.poids).to be > pauvre.poids
  end

  it 'ajoute une deuxième allitération de la fenêtre si elle dépasse le hasard de sa position seule' do
    analyse = described_class::Analyse.new(described_class.emplacements(Claudel.analyser(['a b c'])), cfg, factor)
    loi = { paire: [3.0, 1.0], voyelle: [1.5, 1.0], consonne: [1.5, 1.0] }
    v = { emplacement: :voyelle, s: 2.0, poids: 1.0 }
    c1 = { emplacement: :consonne, s: 3.0, poids: 1.0 }
    c2 = { emplacement: :consonne, s: 2.5, poids: 1.0 }
    faible = { emplacement: :consonne, s: 1.5, poids: 1.0 }
    gains = analyse.send(:gains, [v, c1, c2, faible], loi)
    expect(gains.values.sum).to be_within(1e-9).of((5.0 - 3.5) + (2.5 - 2.0)) # la loi nulle de la paire une fois
    expect(gains).not_to have_key(faible)
  end

  it 'ne compte pas un mot répété comme une allitération (« Bébé solo »), mais un dérivé si (« pourprée »)' do
    lines = ['Sa maman son papa', 'ses mamans', 'ses papas', 'son papa', 'sa maman']
    m = insistances(lines).find { |x| x.forme == 'm' }
    expect(m&.occurrences.to_a.map(&:mot).count { |w| w.downcase.start_with?('maman') }).to be <= 2
    expect(described_class.meme_mot?('maman', 'Mamans')).to be(true)
    expect(described_class.forme_mot('Mamans')).to eq('maman')
    expect(described_class.meme_mot?('l’ami', 'amis')).to be(true)
    expect(described_class.forme_mot('Été')).to eq('ete')
    expect(described_class.meme_mot?('pourpre', 'pourprée')).to be(false)
  end

  it 'Richesse.toutes : la richesse de chaque occurrence, comme Richesse.de une à une' do
    slots = described_class.emplacements(Claudel.analyser(['Les fleurs, leurs odeurs, leurs senteurs',
                                                           'la splendeur des odeurs', 'pourpre pourprée, la pourpre']))
    idx = slots.each_index.to_a
    %i[voyelle consonne].each do |slot|
      attendues = idx.to_h { |i| [i, described_class::Richesse.de(slots, idx, i, slot)] }
      expect(described_class::Richesse.toutes(slots, idx, slot)).to eq(attendues)
      expect(attendues.values).to include(1, 2)
    end
  end

  it 'borne la mémoire des surprises' do
    stub_const('Claudel::Insistance::Statistiques::MEMO_MAX', 3)
    stats = described_class::Statistiques
    attendue = stats.surprise(12, 4, 0.05)
    (5..12).each { |n| stats.surprise(n, 3, 0.07) }
    expect(stats.instance_variable_get(:@surprise).size).to be <= 3
    expect(stats.surprise(12, 4, 0.05)).to eq(attendue)
  end

  it 'ne laisse aucun retour aux mots grammaticaux d’une suite qui n’est faite que d’eux (« sa son ses sans »)' do
    lines = ['Sa maman son papa', 'ses mamans', 'ses papas', 'son papa', 'sa maman', 'son papa sans maman',
             'sa maman sans papa']
    slots = described_class.emplacements(Claudel.analyser(lines))
    analyse = described_class::Analyse.new(slots, cfg, factor)
    s = analyse.send(:candidats, :consonne).select { |c| c[:snd] == 's' }
    expect(s).not_to be_empty
    s.each { |c| expect(c[:idx].map { |i| slots[i].mot.downcase }.tally.values.max).to eq(1) }
  end

  it 'attend plus de surprise du hasard dans une fenêtre plus longue (loi nulle)' do
    null = described_class.normes(cfg)[:null]
    expect(null[16][:paire][0]).to be > null[8][:paire][0]
    expect(null[8][:paire][0]).to be > null[4][:paire][0]
    expect(null[16][:consonne][0]).to be < null[16][:paire][0]
  end

  it 'tient chaque partie d’un verbe suivi de pronoms pour un mot (« dis-moi »)' do
    slots = described_class.emplacements(Claudel.analyser(['Dis-moi, dis-moi donc']))
    expect(slots.map(&:mot)).to eq(%w[Dis-moi Dis-moi dis-moi dis-moi donc])
    expect(slots.map(&:partie)).to eq(%w[Dis moi dis moi donc])
    expect(slots.map(&:id_mot).uniq.size).to eq(5)
    # le second « moi » répète le premier : ni occurrence ni essai dans la fenêtre
    fenetres = Claudel::Insistance::Fenetres.new(slots, Claudel::Criteres::Insistances::DEFAUTS[:insistances])
    expect(fenetres.sans_mots_repetes([0, 1, 2, 3, 4])).to eq([0, 1, 4])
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
      expect(i_cluster(cfg).total).to be > i_cluster(penalized)&.total.to_f
    end
  end
end

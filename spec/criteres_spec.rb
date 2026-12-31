# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Claudel::Criteres do
  it 'enregistre les quatre critères' do
    expect(described_class.tous.map(&:cle)).to contain_exactly(:rimes, :echos, :insistances, :motifs_rythmiques)
  end

  it 'laisse Module#name intact (la clé du critère est .cle)' do
    expect(described_class.tous.map(&:name)).to all(start_with('Claudel::Criteres::'))
  end

  it 'fusionne la config sur les défauts, sous-hashes compris' do
    defaults = { a: 1, nested: { x: 1, y: 2 } }
    merged = described_class.fusionner_reglages(defaults, { nested: { y: 3 }, b: 4 })
    expect(merged).to eq(a: 1, nested: { x: 1, y: 3 }, b: 4)
    expect(defaults).to eq(a: 1, nested: { x: 1, y: 2 }) # défauts intacts
  end
end

RSpec.describe Claudel::Criteres::Echos do
  # proximité(d) = (d/(d+2)) · e^(−d/40)
  def prox(distance)
    (distance / (distance + 2.0)) * Math.exp(-distance / 40.0)
  end

  # vers de 5 syllabes (pas de césure hors de 8, 12 et 14 syllabes) ; seule la
  # dernière est en position, les syllabes 0 à 3 sont libres
  def vers(syllabes, mots) = fake_analysis(syllabes, mots)

  it 'sature une chaîne proche de la même forme (préfixe « dé- » répété)' do
    poem = [vers(%w[de ka de pu de mi de lo de], %w[dea ka deb pu dec mi ded lo dee])]
    paires = described_class.expliquer(poem).find { |r| r.forme == 'de' }.paires
    expect(paires.size).to eq(4) # 5 « de » proches : une seule chaîne
    expect(paires.map { |p| p[:saturation] }).to eq([1, 2, 3, 4].map { |k| k**-0.5 })
    sans = described_class.expliquer(poem, saturation: 0).find { |r| r.forme == 'de' }
    expect(sans.total).to be > paires.sum { |p| p[:contribution] }
  end

  it 'compte un écho de syllabes hors position : valeur × proximité en phones' do
    poem = [vers(%w[ʁa ko ʁa mi lu], %w[aa ko bb mi lu])]
    rep = described_class.expliquer(poem).find { |r| r.forme == 'ʁa' }
    expect(rep.paires.first[:valeur]).to eq(2.0)
    expect(rep.total).to be_within(1e-9).of(2.0 * prox(4))
  end

  it 'pénalise un écho venant du même mot (×0.1)' do
    distinct = [vers(%w[ʁa ko ʁa mi lu], %w[aa ko bb mi lu])]
    same = [vers(%w[ʁa ko ʁa mi lu], %w[aa ko aa mi lu])]
    total = ->(poem) { described_class.expliquer(poem).find { |r| r.forme == 'ʁa' }.total }
    expect(total.call(same)).to be_within(1e-9).of(total.call(distinct) * 0.1)
  end

  it 'prend la forme de la rime : voyelle et coda, sans l’attaque (« tɑ̃s » … « dɑ̃s »)' do
    poem = [vers(%w[tɑ̃s ko dɑ̃s mi lu], %w[tance ko dense mi lu])]
    expect(described_class.expliquer(poem).map(&:forme)).to include('ɑ̃s')
  end

  it 'donne plus à un écho riche, mesuré à la fin des deux mots (« enchanté » … « chanté »)' do
    riche = analysis_words(%w[ɑ̃ ʃɑ̃ te ki ʃɑ̃ te ki lu mo], [['enchanté', 0, 2], ['ki', 3, 3], ['chanté', 4, 5],
                                                           ['ki', 6, 6], ['lu', 7, 7], ['mo', 8, 8]])
    rep = described_class.expliquer([riche]).find { |r| r.forme == 'te' }
    expect(rep.paires.first[:valeur]).to eq(4.0) # /ʃɑ̃te/
  end

  it 'laisse aux rimes les paires dont les deux syllabes sont en position' do
    poem = [vers(%w[ko mi lu pa ʁɛl], %w[ko mi lu pa rel]), vers(%w[to bi su fa ʁɛl], %w[to bi su fa rel])]
    expect(described_class.expliquer(poem).map(&:forme)).not_to include('ɛl')
  end

  describe 'syllabes inversées' do
    def inversions(poem) = described_class.expliquer(poem).select { |r| r.type == :inversee }

    it 'ne compte pas deux syllabes identiques comme une inversion (sœur … douceur)' do
      expect(inversions([vers(%w[sœʁ ta sœʁ ki lu], %w[sœur ta douceur ki lu])])).to be_empty
    end

    it 'compte une syllabe et sa lecture renversée, au prix d’un écho de même longueur (cher … rêche)' do
      reps = inversions([vers(%w[ʃɛʁ ta ʁɛʃ ki lu], %w[cher ta rêche ki lu])])
      expect(reps.map { |r| [r.forme, r.valeur] }).to eq([['ʁɛʃ↔ʃɛʁ', 3.0]])
      expect(reps.first.paires.map { |p| [p[:premiere].lecture, p[:seconde].lecture, p[:distance]] })
        .to eq([%w[ʃɛʁ ʁɛʃ] + [5]])
    end

    it 'ne compte que les paires consécutives qui changent de sens' do
      inv = inversions([fake_analysis(%w[sœʁ sœʁ ʁœs ʁœs sœʁ], %w[ba be bi bo bu])]).first
      expect(inv.paires.map { |p| [p[:premiere].lecture, p[:seconde].lecture] }).to eq([%w[sœʁ ʁœs], %w[ʁœs sœʁ]])
    end
  end

  describe 'mots grammaticaux (niveaux_mots)' do
    def echo(poem, forme, **config) = described_class.expliquer(poem, config).find { |r| r.forme == forme }

    it 'compte 0,2 un écho porté par un mot grammatical, ou l’ignore si on le demande' do
      poem = [vers(%w[de ko de mi lu], %w[de ko de mi lu])]
      paire = echo(poem, 'de').paires.first
      expect(paire[:niveau]).to eq(0.2)
      plein = paire.values_at(:valeur, :proximite, :facteur_mot).reduce(:*)
      expect(paire[:contribution]).to be_within(1e-12).of(plein * 0.2)
      expect(echo(poem, 'de', ignorer_syllabes_fonctionnelles: true)).to be_nil
      expect(echo(poem, 'de', niveaux_mots: { faible: 0 })).to be_nil
    end

    it 'compte en plein « pas » nom, et 0,7 « pas » de la négation' do
      nom = [vers(%w[se pa lu kɔ̃ pa mi], %w[ses pas lu com repas mi])]
      negation = [vers(%w[nə pa lu kɔ̃ pa mi], %w[ne pas lu com repas mi])]
      expect(echo(nom, 'pa').paires.first[:niveau]).to eq(1.0)
      expect(echo(negation, 'pa').paires.first[:niveau]).to eq(0.7)
    end

    it 'laisse entier l’écho de deux mots pleins qu’un mot faible sépare' do
      sans = [vers(%w[ʃa lɑ̃ mi ko su lɑ̃ tu fo], %w[cha lent mi ko su talent tu fo])]
      avec = [vers(%w[ʃa lɑ̃ mi dɑ̃ su lɑ̃ tu fo], %w[cha lent mi dans su talent tu fo])]
      expect(echo(avec, 'lɑ̃').total).to be_within(1e-12).of(echo(sans, 'lɑ̃').total)
    end
  end

  it 'proximité pénalise le trop proche et décroît au loin' do
    cfg = described_class::DEFAUTS
    expect(described_class.proximite(1, cfg)).to be < described_class.proximite(9, cfg)
    expect(described_class.proximite(9, cfg)).to be > described_class.proximite(200, cfg)
  end

  it 'proximité identique avec des réglages entiers ou flottants (pas de division entière)' do
    ints = described_class::DEFAUTS.merge(proximite_a: 2, proximite_lambda: 60)
    floats = described_class::DEFAUTS.merge(proximite_a: 2.0, proximite_lambda: 60.0)
    [1, 9, 30, 61].each do |d|
      expect(described_class.proximite(d, ints)).to be_within(1e-12).of(described_class.proximite(d, floats))
    end
  end
end

RSpec.describe Claudel::Criteres::Insistances do
  it 'ne compte pas un son isolé répété : seulement les insistances' do
    poem = [fake_analysis(%w[ʁa ko], %w[ra ko]), fake_analysis(%w[ʁi pu], %w[ri pu])]
    expect(described_class.score_brut(poem)).to eq(0.0)
  end

  it 'trouve une allitération serrée (« Pour qui sont ces serpents qui sifflent sur vos têtes »)' do
    poem = Claudel.analyser(['Pour qui sont ces serpents qui sifflent sur vos têtes ?'])
    expect(described_class.expliquer(poem).map(&:forme)).to include('s')
  end
end

RSpec.describe Claudel::Racines do
  def compose?(mot1, mot2) = described_class.compose?(mot1, mot2, 4)

  it 'reconnaît un mot et son composé : un préfixe, puis le début de l’autre mot' do
    [%w[armée désarmée], %w[passé surpassé], %w[Livre délivrant], %w[portée Emportée], %w[code décodé],
     %w[raison déraison], %w[chanté enchanté], %w[tenir entretenir], %w[ouvert entrouvert],
     %w[heure bonheur], %w[heure malheur], %w[soir Bonsoir],
     ['l’armée', 'désarmée']].each do |a, b|
      expect(compose?(a, b)).to be(true), "#{a} / #{b}"
      expect(compose?(b, a)).to be(true), "#{b} / #{a}"
    end
  end

  it 'reconnaît « a » et « ra » suivis d’une consonne doublée (« ap-porte », « rap-porte »)' do
    [%w[porte apporte], %w[porte rapporte], %w[rosée Arrosée], %w[tendre attendre]].each do |a, b|
      expect(compose?(a, b)).to be(true), "#{a} / #{b}"
    end
    expect(compose?('mener', 'amener')).to be(false) # une lettre, consonne simple
    expect(compose?('peler', 'appeler')).to be(true) # une rencontre : la liste ne sait pas la voir
  end

  it 'reconnaît le préfixe suivi d’un trait d’union (« demi-jour », « sous-bois »)' do
    [%w[jour demi-jour], %w[bois Sous-bois], %w[voix mi-voix], %w[aimée bien-aimée], %w[poison contre-poison],
     %w[temps entre-temps], %w[inventeurs ré-inventeurs]].each do |a, b|
      expect(compose?(a, b)).to be(true), "#{a} / #{b}"
      expect(compose?(b, a)).to be(true), "#{b} / #{a}"
    end
  end

  it 'ne prend pas pour un préfixe le premier mot d’un autre mot à trait d’union' do
    [%w[bas là-bas], %w[ciel arc-en-ciel], %w[champ sur-le-champ], %w[midi après-midi], %w[fleur chou-fleur],
     %w[tendu sous-entendu]].each do |a, b|
      expect(compose?(a, b)).to be(false), "#{a} / #{b}"
    end
  end

  it 'ne prend pas pour un composé un mot qui en contient un autre sans préfixe' do
    [%w[rose prose], %w[raison floraison], %w[jour toujours], %w[temps printemps], %w[séant l’océan],
     %w[ancrée encrée], %w[aimer aimés], %w[rose déposé]].each do |a, b|
      expect(compose?(a, b)).to be(false), "#{a} / #{b}"
    end
    expect(compose?(nil, 'a')).to be(false)
    expect(compose?('or', 'encor')).to be(false) # racine plus courte que longueur_racine_min
  end

  it 'ne cherche un composé qu’entre deux mots lexicaux' do
    expect(compose?('mais', 'jamais')).to be(false)
    expect(compose?('tout', 'surtout')).to be(false)
  end

  it 'donne à une paire l’un de trois facteurs : même mot, composé, autre' do
    cfg = { penalite_mot: 0.1, penalite_compose: 0.7, longueur_racine_min: 4 }
    { %w[raison raisons] => 0.1, %w[raison déraison] => 0.7, %w[raison floraison] => 1.0,
      %w[dans Dans] => 0.1, %w[dans danse] => 1.0, %w[mais jamais] => 1.0 }.each do |(a, b), facteur|
      expect(described_class.facteur(a, b, cfg)).to eq(facteur), "#{a} / #{b}"
    end
    expect(described_class.facteur('raison', 'déraison', cfg.merge(penalite_compose: 1.0))).to eq(1.0)
  end
end

RSpec.describe Claudel::Unites do
  it 'détecte même mot et dérivés par préfixe commun' do
    expect(described_class.identique_ou_derive?('aimer', 'aimés', 4)).to be(true)
    expect(described_class.identique_ou_derive?('maison', 'maisons', 4)).to be(true)
    expect(described_class.identique_ou_derive?('chat', 'chien', 4)).to be(false)
    expect(described_class.identique_ou_derive?(nil, 'a', 4)).to be(false)
  end

  it 'ne tient jamais un mot grammatical et un mot lexical pour le même mot' do
    [%w[dans danse], %w[mais maison], %w[comme commence], %w[la là], %w[sur sûr], %w[pour pourpre]].each do |a, b|
      expect(described_class.identique_ou_derive?(a, b, 4)).to be(false), "#{a} / #{b}"
      expect(described_class.identique_ou_derive?(b, a, 4)).to be(false), "#{b} / #{a}"
    end
    # deux mots grammaticaux, deux mots lexicaux : comme avant
    [%w[dans Dans], %w[quelque quelques], %w[danse dansait], %w[maison maisons]].each do |a, b|
      expect(described_class.identique_ou_derive?(a, b, 4)).to be(true), "#{a} / #{b}"
    end
  end

  describe 'verbe suivi de pronoms (PartiesMots)' do
    def parties(vers)
      analyse = Claudel.analyser([vers]).first
      table = Claudel::PartiesMots.du_vers(analyse)
      analyse.syllabes.each_index.map { |i| table[i] }.chunk_while { |a, b| a.equal?(b) }.map(&:first)
    end

    it 'donne à chaque syllabe la partie où s’écrit sa voyelle' do
      expect(parties('Aura-t-il vu')).to eq(%w[Aura il vu])
      expect(parties('Dis-le-moi')).to eq(%w[Dis le moi])
      expect(parties('que voulez-vous')).to eq(%w[que voulez vous])
      expect(parties('Qu’a-t-elle dit')).to eq(%w[Qu’a elle dit])
      expect(parties('Allez-vous-en')).to eq(%w[Allez vous en])
      expect(parties("Va-t'en donc")).to eq(%w[Va t'en donc])
    end

    it 'laisse entiers les autres mots à trait d’union' do
      expect(parties('lui-même là-bas')).to eq(%w[lui-même là-bas])
      expect(parties('peut-être celle-là')).to eq(%w[peut-être celle-là])
    end

    it 'laisse le mot entier sans les lettres de scansion (Analyse#graphies)' do
      sans = analysis_words(%w[vu le vu], [['voulez-vous', 0, 2]])
      expect(Claudel::PartiesMots.du_vers(sans).values.uniq).to eq(%w[voulez-vous])
    end

    it 'garde la surface entière dans +mot+ (rapports), la partie dans +partie+' do
      poeme = Claudel.analyser(['Il ne pense qu’à vous', 'Dites, que voulez-vous'])
      paire = Claudel::Criteres::Rimes.expliquer(poeme).find { |r| r.forme == 'vu' }.paires.first
      expect([paire[:premiere].mot, paire[:seconde].mot]).to eq(%w[vous voulez-vous])
      expect([paire[:premiere].partie, paire[:seconde].partie]).to eq(%w[vous vous])
      expect(paire[:facteur_mot]).to eq(0.1) # « vous » rime avec lui-même
    end

    it 'ne tient pas « aura-t-il » et « fera-t-il » pour un même mot' do
      poeme = Claudel.analyser(['Aura-t-il froid, fera-t-il beau'])
      echos = Claudel::Criteres::Echos.expliquer(poeme)
      paires = echos.flat_map(&:paires).map { |p| [p[:premiere].partie, p[:seconde].partie, p[:facteur_mot]] }
      expect(paires).to include(['Aura', 'fera', 1.0], ['il', 'il', 0.1])
    end

    def paires_echos(vers)
      Claudel::Criteres::Echos.expliquer(Claudel.analyser(vers)).flat_map(&:paires)
                              .map { |p| [p[:premiere].partie, p[:seconde].partie, p[:facteur_mot], p[:contribution]] }
    end

    it 'ne compte pas l’écho de deux parties d’un même verbe à pronoms (« Crois-moi »)' do
      expect(paires_echos(['Crois-moi, dit la voix'])).to include(['Crois', 'moi', 0.0, 0.0])
    end

    it 'compte l’écho d’une partie avec la même partie d’une autre forme, sans rang perdu' do
      poeme = Claudel.analyser(['Crois-moi, je sais, crois-moi'])
      paires = Claudel::Criteres::Echos.expliquer(poeme).flat_map(&:paires)
      lues = paires.map { |p| [p[:premiere].partie, p[:seconde].partie, p[:facteur_mot], p[:saturation]] }
      # la paire du milieu est la première de sa chaîne : celles qui ne comptent pas n'ont pas de rang
      expect(lues).to eq([['Crois', 'moi', 0.0, 1.0], ['moi', 'crois', 1.0, 1.0], ['crois', 'moi', 0.0, 1.0]])
    end

    it 'reconnaît deux parties d’une même forme, pour les rimes comme pour les échos (meme_forme?)' do
      occ = Struct.new(:vers, :debut_forme, :partie)
      meme = ->(a, b) { Claudel::PartiesMots.meme_forme?(occ.new(*a), occ.new(*b)) }
      expect(meme.call([0, 2, 'Crois'], [0, 2, 'moi'])).to be(true)
      expect(meme.call([0, 2, 'voulez'], [0, 2, 'voulez'])).to be(false) # deux syllabes du verbe : un mot
      expect(meme.call([0, 2, 'Crois'], [1, 2, 'moi'])).to be(false) # autre vers
      expect(meme.call([0, 2, 'Crois'], [0, 5, 'moi'])).to be(false) # autre forme du même vers
      expect(meme.call([0, nil, 'peut-être'], [0, nil, 'peut-être'])).to be(false) # mot entier
    end
  end

  it 'compare les mots sans leur élision, apostrophe droite ou courbe' do
    [['l’amour', 'amour'], ["d'amour", 'l’Amour'], ["l'été", 'l’été'], ['jusqu’ici', 'ici'],
     ['d’l’eau', 'l’eau']].each do |a, b|
      expect(described_class.identique_ou_derive?(a, b, 4)).to be(true), "#{a} / #{b}"
    end
    [['l’arbre', 'l’argent'], ['qu’ici', 'qu’ils'], ['s’efface', 's’effectue']].each do |a, b|
      expect(described_class.identique_ou_derive?(a, b, 4)).to be(false), "#{a} / #{b}"
    end
  end

  it 'ne retire que l’élision devant voyelle ou h' do
    { 'l’Été' => 'ete', 'l’herbe' => 'herbe', 'l’œil' => 'œil', 'c’qu’il' => 'il', 'm’sieur' => "m'sieur",
      'presqu’île' => "presqu'ile", 'aujourd’hui' => "aujourd'hui", 'l’' => "l'" }.each do |mot, forme|
      expect(described_class.normaliser_mot(mot)).to eq(forme)
    end
  end

  it 'ne compte presque pas une rime d’un mot avec lui-même élidé (« l’amour » / « amour »)' do
    rimes = ->(fin) { Claudel.score(['Il a perdu l’amour', "Elle rêve #{fin}"]).criteres[:rimes][:brut] }
    expect(rimes.call('d’amour')).to be < rimes.call('toujours') / 3
  end

  it 'détecte les mots fonctionnels (listes scansion + fragments clitiques)' do
    expect(described_class.mot_fonctionnel?('de')).to be(true)
    expect(described_class.mot_fonctionnel?('n’est')).to be(true)
    expect(described_class.mot_fonctionnel?('l’ombre')).to be(false)
    expect(described_class.mot_fonctionnel?('qu’amer')).to be(false)
    expect(described_class.mot_fonctionnel?('miroir')).to be(false)
    expect(described_class.mot_fonctionnel?(nil)).to be(false)
  end
end

RSpec.describe Claudel::Rime do
  it 'garde le w de « oi » dans la rime (« soir » : /waʁ/, « regard » : /aʁ/)' do
    expect(described_class.forme(%w[s w a ʁ], 0, 4, 2)).to eq('waʁ')
    expect(described_class.forme(%w[g a ʁ], 0, 3, 2)).to eq('aʁ')
    expect(described_class.forme(%w[f j ɛ ʁ], 0, 4, 2)).to eq('ɛʁ') # « fière » rime avec « père »
    expect(described_class.voyelle_finale(%w[ʁ w a], 0, 3)).to eq('wa')
    expect(described_class.voyelle_finale(%w[ʒ a], 0, 2)).to eq('a')
  end

  it 'ne fait pas rimer « soir » et « regard », ni « roi » et « déjà »' do
    formes = lambda do |fin1, fin2|
      poeme = Claudel.analyser(["Il marche vers #{fin1}", "Elle cherche #{fin2}"])
      fins = [fin1, fin2].map { |fin| fin[/\S+\z/] }
      Claudel::Criteres::Rimes.expliquer(poeme).select { |r| (fins - r.occurrences.map(&:mot)).empty? }
    end
    expect(formes.call('le soir', 'un miroir')).not_to be_empty
    expect(formes.call('le soir', 'un regard')).to be_empty
    expect(formes.call('le roi', 'le combat')).to be_empty
    expect(formes.call('le bras', 'le combat')).not_to be_empty
  end
end

RSpec.describe Claudel::Criteres::Rimes do
  describe 'e caduc prononcé' do
    # Les vers et leurs lectures imposées ; contributions des paires des deux mots.
    def paires(vers, lectures, mots, config = {})
      poeme = Claudel.analyser(vers, mode: :contemporain, transcriptions: lectures)
      reps = described_class.expliquer(poeme, config).select { |rep| (mots - rep.occurrences.map(&:mot)).empty? }
      reps.map { |rep| [rep.forme, rep.e_dit || false, rep.total.round(3)] }
    end

    let(:page) { ['la page bleue', 'un nuage'] }

    it 'compare « page » (pa.ʒə) et « nuage » sans le e, à ×0.7' do
      expect(paires(page, { 0 => 'la-ˈpa-ʒə |-ˈblø', 1 => 'œ̃-ˈnɥaʒ' }, %w[page nuage])).to eq([['aʒ', false, 0.98]])
      expect(paires(page, { 0 => 'la-ˈpaʒ |-ˈblø', 1 => 'œ̃-ˈnɥaʒ' }, %w[page nuage])).to eq([['aʒ', false, 1.4]])
    end

    it 'compte en entier quand les deux e sont dits, en fin de vers aussi' do
      lectures = { 0 => 'la-ˈpa-ʒə |-ˈblø', 1 => 'œ̃-ˈnɥa-ʒə' }
      expect(paires(page, lectures, %w[page nuage])).to eq([['aʒ', false, 1.4]])
      expect(paires(['la ville', 'une salle'], { 0 => 'la-ˈvi-lə', 1 => 'yn-ˈsa-lə' }, %w[ville salle])).to be_empty
    end

    it 'tient « passe » (pa.sə) et « pas » pour un écho, à ×0.3' do
      vers = ['ça passe vite', 'il compte ses pas']
      lectures = { 0 => 'sa-ˈpa-sə |-ˈvit', 1 => 'il-ˈkɔ̃t |-se-ˈpa' }
      expect(paires(vers, lectures, %w[passe pas])).to eq([['pa', true, 0.42]])
      expect(paires(vers, lectures, %w[passe pas], facteur_echo_e_dit: nil)).to be_empty
    end

    it 'ne défait pas une rime pleine quand un mot au e dit s’intercale' do
      vers = ['un nuage', 'la page bleue', 'un visage']
      lectures = { 0 => 'œ̃-ˈnɥaʒ', 1 => 'la-ˈpa-ʒə |-ˈblø', 2 => 'œ̃-vi-ˈzaʒ' }
      rime = described_class.expliquer(Claudel.analyser(vers, mode: :contemporain, transcriptions: lectures)).first
      liens = rime.paires.map { |p| [p[:premiere].mot, p[:seconde].mot, p[:contribution].round(2)] }
      expect(liens).to eq([['nuage', 'page', 0.98], ['nuage', 'visage', 2.0]])
    end

    it 'donne la fin de la rime, consonne du e comprise' do
      poeme = Claudel.analyser(page, mode: :contemporain, transcriptions: { 0 => 'la-ˈpa-ʒə |-ˈblø', 1 => 'œ̃-ˈnɥaʒ' })
      rime = described_class.expliquer(poeme).find { |r| r.forme == 'aʒ' }
      phones = poeme.flat_map { |a| a.sons.flat_map(&:phones) }
      expect(rime.occurrences.map { |o| phones[(o.fin - 1)..o.fin].join }).to all(eq('aʒ'))
    end
  end

  describe 'proximité en vers (règle des deux couleurs, puis rime distante)' do
    # Une rime de 3 phones par lettre du schéma ; vers de 3 syllabes (trop
    # courts pour une césure), premières syllabes toutes distinctes -> seules les fins
    # de vers peuvent se répéter.
    rhymes = { 'A' => 'bɛl', 'B' => 'ʁoz', 'C' => 'mɔʁ', 'D' => 'nɥi', 'E' => 'ʒuʁ' }
    scheme_poem = lambda do |scheme|
      scheme.delete(' ').chars.each_with_index.map do |letter, i|
        fake_analysis(["k#{i}", "t#{i}", rhymes.fetch(letter)], ["a#{i}", "b#{i}", "c#{i}"])
      end
    end

    {
      'rimes plates' => 'AABB',
      'rimes croisées' => 'ABAB',
      'rimes embrassées' => 'ABBA',
      'sonnet (tercets ccd eed)' => 'ABBA ABBA CCD EED',
      'sonnet (tercets ccd ede)' => 'ABBA ABBA CCD EDE',
      'ballade (huitain ababbcbc)' => 'ABABBCBC',
      'terza rima' => 'ABA BCB CDC'
    }.each do |name, scheme|
      it "ne pénalise aucune paire : #{name} (#{scheme})" do
        reps = described_class.expliquer(scheme_poem.call(scheme))
        pairs = reps.flat_map(&:paires)
        expect(pairs.map { |p| p[:ecart_vers] }.max).to be <= 3
        expect(pairs.map { |p| p[:proximite] }).to all(eq(1.0))
        expect(reps.sum(&:total)).to be_within(1e-9).of(3.0 * pairs.size) # 3 phones × poids 1.0
      end
    end

    it 'au-delà de 3 vers, décroît d’autant plus lentement que la rime est épaisse' do
      cfg = described_class::DEFAUTS
      # Δv = 10 : e^(−(10 − 3) / (4.0 · phones / 2))
      expect(described_class.proximite_vers(10, 2.0, cfg)).to be_within(1e-12).of(Math.exp(-7 / 4.0))
      expect(described_class.proximite_vers(10, 4.0, cfg)).to be_within(1e-12).of(Math.exp(-7 / 8.0))
      expect(described_class.proximite_vers(4, 2.0, cfg)).to be < 1.0
      expect(described_class.proximite_vers(0, 2.0, cfg)).to eq(1.0) # même vers (rime interne)
    end

    it 'une forme répétée loin compte moins qu’à 3 vers ; lambda_rime: nil désactive' do
      near = scheme_poem.call('ABBA') # A : Δv = 3
      far = scheme_poem.call("A#{'BC' * 5}A") # A : Δv = 11
      a_total = ->(poem, cfg) { described_class.expliquer(poem, cfg).find { |r| r.forme == 'ɛl' }.total }
      expect(a_total.call(far, {})).to be < a_total.call(near, {})
      expect(a_total.call(far, lambda_rime: nil)).to eq(a_total.call(near, {}))
    end
  end

  it 'compte la rime de fin de vers (poids 1.0) entre deux vers' do
    poem = [fake_analysis(%w[la bɛl], %w[pa bel]), fake_analysis(%w[ʁɛ bɛl], %w[ʁo pel])]
    # fin de vers 'bɛl' dans les deux vers -> 1 paire, valeur 3 phones × min(1.0, 1.0)
    # 'la' et 'ʁɛ' ne sont pas en position (pas de césure dans 2 syllabes) -> 0
    expect(described_class.score_brut(poem)).to be_within(0.001).of(3.0)
  end

  describe 'rime : de la voyelle à la fin, sans l’attaque' do
    rime = lambda do |syl1, mots1, syl2, mots2, config = {}|
      poem = [analysis_words(syl1, mots1), analysis_words(syl2, mots2)]
      described_class.expliquer(poem, config).find { |r| r.occurrences.all? { |o| o.classe == :fin_de_vers } }
    end

    it 'fait rimer « grisâtres » et « âtre » (attaques z / rien)' do
      rep = rime.call(%w[ny a ʒə gʁi zatʁ], [['nuages', 0, 2], ['grisâtres', 3, 4]],
                      %w[ʁə tʁu ve lœʁ atʁ], [['retrouver', 0, 2], ['leur', 3, 3], ['âtre', 4, 4]])
      expect(rep.forme).to eq('atʁ')
      expect(rep.paires.first[:contribution]).to be_within(1e-9).of(3.0)
    end

    it 'fait rimer « amour » et « toujours » (/uʁ/)' do
      rep = rime.call(%w[mɔ̃ na muʁ], [['mon', 0, 0], ['amour', 1, 2]],
                      %w[a tu ʒuʁ], [['à', 0, 0], ['toujours', 1, 2]])
      expect(rep.forme).to eq('uʁ')
    end

    it 'prend la consonne d’appui d’une voyelle finale : « blés » / « mêlés » (/le/)' do
      rep = rime.call(%w[de ble], [['des', 0, 0], ['blés', 1, 1]], %w[mɛ le], [['mêlés', 0, 1]])
      expect(rep.forme).to eq('le')
    end

    it 'compte une rime pauvre, voyelle seule en fin de vers (« ami » / « fini ») : valeur 1' do
      rep = rime.call(%w[a mi], [['ami', 0, 1]], %w[fi ni], [['fini', 0, 1]])
      expect(rep.pauvre).to be(true)
      expect(rep.forme).to eq('i')
      expect(rep.paires.first[:contribution]).to be_within(1e-9).of(1.0)
    end

    it 'rime pauvre : ni sur un schwa, ni avec valeur_rime_pauvre: nil' do
      schwa = [analysis_words(%w[sɔ̃ bʁə], [['sombre', 0, 1]]), analysis_words(%w[ly mjɛ ʁə], [['lumière', 0, 2]])]
      expect(described_class.expliquer(schwa).select(&:pauvre)).to be_empty
      poem = [analysis_words(%w[a mi], [['ami', 0, 1]]), analysis_words(%w[fi ni], [['fini', 0, 1]])]
      expect(described_class.score_brut(poem, valeur_rime_pauvre: nil)).to eq(0.0)
    end

    it 'rime pauvre : seulement en fin de vers, et pas en plus d’une rime de même forme' do
      # « aimé » … « semé » riment en /me/ (2) ; « porté », entre les deux, rime pauvre avec chacun
      poem = [analysis_words(%w[ɛ me], [['aimé', 0, 1]]), analysis_words(%w[pɔʁ te], [['porté', 0, 1]]),
              analysis_words(%w[sə me], [['semé', 0, 1]])]
      reps = described_class.expliquer(poem)
      pauvre = reps.find(&:pauvre)
      expect(pauvre.paires.map { |p| [p[:premiere].vers, p[:seconde].vers] }).to eq([[0, 1], [1, 2]])
      expect(reps.find { |r| r.forme == 'me' }.total).to be_within(1e-9).of(2.0)
      expect(pauvre.occurrences.map(&:classe)).to all(eq(:fin_de_vers))
    end

    it 'donne plus à une rime riche : « floraison » / « raison » (/ʁɛzɔ̃/) plutôt que « poison » (/zɔ̃/)' do
      riche = rime.call(%w[flɔ ʁɛ zɔ̃], [['floraison', 0, 2]], %w[ʁɛ zɔ̃], [['raison', 0, 1]])
      suffisante = rime.call(%w[pwa zɔ̃], [['poison', 0, 1]], %w[ʁɛ zɔ̃], [['raison', 0, 1]])
      expect(riche.paires.first[:contribution]).to be_within(1e-9).of(4.0)
      expect(suffisante.paires.first[:contribution]).to be_within(1e-9).of(2.0)
    end

    it 'compte ×0,7 un mot et son composé : « enchanté » / « chanté », « déraison » / « raison »' do
      compose = rime.call(%w[ɑ̃ ʃɑ̃ te], [['enchanté', 0, 2]], %w[ʃɑ̃ te], [['chanté', 0, 1]])
      expect(compose.paires.first[:facteur_mot]).to eq(0.7)
      expect(compose.paires.first[:contribution]).to be_within(1e-9).of(2.8) # /ʃɑ̃te/ : 4 × 0,7
      autre = rime.call(%w[de ʁɛ zɔ̃], [['déraison', 0, 2]], %w[ʁɛ zɔ̃], [['raison', 0, 1]])
      expect(autre.paires.first[:contribution]).to be_within(1e-9).of(2.8)
      plein = rime.call(%w[de ʁɛ zɔ̃], [['déraison', 0, 2]], %w[ʁɛ zɔ̃], [['raison', 0, 1]], penalite_compose: 1.0)
      expect(plein.paires.first[:contribution]).to be_within(1e-9).of(4.0)
    end
  end

  it 'pondère la césure (0.7) sous la fin de vers et le groupe (0.4) sous la césure (vers classique)' do
    # vers de 3 syllabes (pas de césure : voir « césure » plus bas), accent de mot ˌ en position 1
    v = ->(mots) { fake_analysis(%w[la bɛl ʁo], mots, accents_mots: [1]) }
    poem = [v.call(%w[pa bel ro]), v.call(%w[ta pel trop])]
    # fin de vers 'ʁo' : 2 phones × 1.0 = 2.0 ; groupe 'ɛl' (mot « bel » : 3 phones communs) × 0.4 = 1.2
    expect(described_class.score_brut(poem)).to be_within(0.001).of(3.2)
  end

  it 'en vers contemporain : pas de césure, fin de groupe à 0.7' do
    v = ->(mots) { fake_analysis(%w[la bɛl ʁo zi], mots, accents_mots: [1], regime: :contemporain) }
    expect(Claudel::Positions.classes(v.call(%w[pa bel ro zi]))).not_to have_value(:cesure)
    # fin de vers 'zi' : 2 × 1.0 ; groupe 'ɛl' : 3 × 0.7 = 2.1
    poem = [v.call(%w[pa bel ro zi]), v.call(%w[ta pel trop assis])]
    expect(described_class.score_brut(poem)).to be_within(0.001).of(4.1)
  end

  it 'exige au moins 2 phones en position (pas de phone seul en fin de vers)' do
    # fin de vers = syllabe 'a' (1 phone) -> repli sur les 2 derniers phones du vers
    poem = [fake_analysis(%w[la a], %w[pa bel]), fake_analysis(%w[ʁa a], %w[ʁo bel])]
    occ = described_class.occurrences_positionnelles(poem, described_class::DEFAUTS)
    fin = occ.select { |o| o.vers == 0 && o.debut == 2 } # dernière syllabe du vers 0
    expect(fin.map(&:forme)).to eq(['aa'])
    expect(fin.first.poids).to eq(1.0)
  end

  it 'compte moins une rime portée par un mot fonctionnel, sauf en fin de vers' do
    # dans le vers : « le » en fin de groupe (accent de mot), fins de vers différentes
    dedans = [fake_analysis(%w[lø pa], %w[le pa], accents_mots: [0]),
              fake_analysis(%w[lø ʁo], %w[le ro], accents_mots: [0])]
    # 'lø' porté par « le » : 2 phones × poids 0.4 × niveau 0.2
    expect(described_class.score_brut(dedans, penalite_mot: 1.0)).to be_within(1e-12).of(0.16)
    ignore = described_class.score_brut(dedans, ignorer_syllabes_fonctionnelles: true, penalite_mot: 1.0)
    expect(ignore).to eq(0.0)

    # en fin de vers, toujours accentuée : « comme » rime avec « pomme »
    fin = [fake_analysis(%w[la pɔm], %w[la pomme]), fake_analysis(%w[tu kɔm], %w[tout comme])]
    expect(described_class.score_brut(fin)).to be_within(0.001).of(2.0) # rime ɔm : 2 phones × poids 1.0
  end

  it 'compte à peine un mot qui rime avec lui-même (refrain : « contact »/« contact »)' do
    vers = ->(syl, mot) { analysis_words(syl, [[mot, 0, 1]]) }
    same = [vers.call(%w[kɔ̃ takt], 'contact'), vers.call(%w[kɔ̃ takt], 'contact')]
    other = [vers.call(%w[kɔ̃ takt], 'contact'), vers.call(%w[ɛ̃ takt], 'intact')]
    pair = ->(poem) { described_class.expliquer(poem).find { |r| r.forme == 'akt' }.paires.first }
    expect(pair.call(same)[:facteur_mot]).to eq(0.1)
    expect(pair.call(other)[:facteur_mot]).to eq(1.0)
    expect(pair.call(same)[:contribution]).to be < pair.call(other)[:contribution]
  end

  it 'surcharger un seul poids de position conserve les autres (pas de crash)' do
    poem = [fake_analysis(%w[la bɛl], %w[pa bel]), fake_analysis(%w[ʁɛ bɛl], %w[ʁo pel])]
    # la rime de fin de vers garde son poids par défaut 1.0
    expect(described_class.score_brut(poem, poids_positions: { cesure: 0.9 })).to be_within(0.001).of(3.0)
  end

  it 'ignore une position dont la forme reste sous phones_min (syllabe d’un phone en début de vers)' do
    # 'a', accentué : 1 phone, rien avant pour compléter
    poem = [fake_analysis(%w[a bɛl], %w[xa bel], accents_mots: [0])]
    formes = lambda do |phones_min|
      cfg = described_class::DEFAUTS.merge(phones_min: phones_min)
      described_class.occurrences_positionnelles(poem, cfg).map(&:forme)
    end
    expect(formes.call(2)).to eq(['ɛl'])
    expect(formes.call(1)).to contain_exactly('a', 'ɛl')
  end

  it 'ignore un vers sans syllabes (ex. ligne mal phonétisée)' do
    empty = fake_analysis([], [], groupes: [])
    expect(Claudel::Positions.classes(empty)).to eq({})
    poem = [empty, fake_analysis(%w[la bɛl], %w[pa bel])]
    expect { described_class.score_brut(poem) }.not_to raise_error
    expect(Claudel.score(poem).score).to be >= 0.0
  end

  describe 'césure (vers classique)' do
    syl12 = %w[a b c d e f g h i j k l].map { "#{_1}a" }
    mots12 = %w[a b c d e f g h i j k l].map { "m#{_1}" }

    it 'à la 6e syllabe de l’alexandrin quand un groupe s’y arrête' do
      v = fake_analysis(syl12, mots12, groupes: [[0, 5, 5], [6, 11, 11]])
      expect(Claudel::Positions.classes(v)[5]).to eq(:cesure)
    end

    it 'pas de césure quand un groupe la traverse (ni dans un mot)' do
      traversee = fake_analysis(syl12, mots12, groupes: [[0, 3, 3], [4, 11, 11]])
      expect(Claudel::Positions.classes(traversee)).not_to have_value(:cesure)
      dans_un_mot = analysis_words(syl12, [['avant', 0, 4], ['lentement', 5, 7], ['apres', 8, 11]])
      expect(Claudel::Positions.classes(dans_un_mot)).not_to have_value(:cesure)
    end

    it 'à la 4e syllabe de l’octosyllabe quand un groupe s’y arrête' do
      v = fake_analysis(syl12.first(8), mots12.first(8), groupes: [[0, 3, 3], [4, 7, 7]])
      expect(Claudel::Positions.classes(v)[3]).to eq(:cesure)
    end

    it 'à la 7e syllabe du vers de 14 quand un groupe s’y arrête' do
      syl14 = syl12 + %w[ma na]
      v = fake_analysis(syl14, mots12 + %w[mm mn], groupes: [[0, 6, 6], [7, 13, 13]])
      expect(Claudel::Positions.classes(v)[6]).to eq(:cesure)
    end

    it 'aucune césure hors de l’alexandrin, de l’octosyllabe et du vers de 14 (ex. 4 ou 10 syllabes)' do
      quatre = fake_analysis(%w[la bɛl ʁo zi], %w[pa bel ro zi], groupes: [[0, 1, 1], [2, 3, 3]])
      expect(Claudel::Positions.classes(quatre)).not_to have_value(:cesure)
      dix = fake_analysis(syl12.first(10), mots12.first(10), groupes: [[0, 4, 4], [5, 9, 9]])
      expect(Claudel::Positions.classes(dix)).not_to have_value(:cesure)
    end

    it 'aucune césure en vers contemporain' do
      v = fake_analysis(syl12, mots12, groupes: [[0, 5, 5], [6, 11, 11]], regime: :contemporain)
      expect(Claudel::Positions.classes(v)).not_to have_value(:cesure)
    end
  end
end

RSpec.describe Claudel::Criteres::MotifsRythmiques do
  it 'cumul score de régularité par vers + récurrence de la signature dominante' do
    # 2 mesures de 2 syllabes -> signature [2,2], score Rythme = 2 par vers
    verse = fake_analysis(%w[la bɛ ʁo zi], %w[pa bel ro zi], groupes: [[0, 1, 1], [2, 3, 3]])
    poem = [verse, verse]
    # (2 vers × score 2 + (2 vers sur la même signature -> +1)) × 4/6 : vers
    # de 4 syllabes, sous pas_min (6)
    expect(described_class.score_brut(poem)).to be_within(0.001).of(5.0 * 4 / 6)
    expect(described_class.score_brut(poem, pas_min: 0)).to be_within(0.001).of(5.0)
  end

  it 'compte en partie les vers courts : des vers d’un mot qui reprennent [1] ne font pas un rythme' do
    sigs = { 0 => [1], 1 => [1], 2 => [1], 3 => [1], 4 => [3, 3], 5 => [3, 3] }
    poem = sigs.keys.map { |i| fake_analysis(["s#{i}"], ["m#{i}"]) }
    allow(Scansion::Rythme).to receive(:signature_mesures) { |a| sigs[poem.index(a)] }
    rec = described_class.expliquer(poem).find { |m| m.type == :recurrence }
    expect(rec.signature).to eq([1])
    expect(rec.valeur).to eq(3)
    expect(rec.total).to be_within(0.001).of(3.0 / 6) # 3 reprises × 1/6
  end

  it 'note les mesures, pas les groupes : le e posttonique ouvre la mesure suivante' do
    # « la rose | belle » : groupes [3, 1] (score 0), mesures la-ˈʁo / zə-ˈbɛl [2, 2] (score 2)
    mots = [%w[la 0 0], %w[rose 1 2], %w[belle 3 3]]
    tokens = mots.map { |w, d, f| Scansion::Accents::Token.new(surface: w, nature: :mot, debut: d.to_i, fin: f.to_i) }
    groupes = [Scansion::Accents::Groupe.new(tokens: tokens[0..1], accent: 1),
               Scansion::Accents::Groupe.new(tokens: tokens[2..2], accent: 3)]
    vers = Scansion::Accents::Analyse.new(texte: 'la rose belle', syllabes: %w[la ʁo zə bɛl], tokens: tokens,
                                          groupes: groupes, temps: [1, 3], accents_mots: [], avertissements: [])
    expect(Scansion::Rythme.signature(vers)).to eq([3, 1])
    expect(described_class.score_brut([vers], pas_min: 0)).to eq(2.0)
  end

  it 'ne crédite la récurrence qu’à la signature dominante (alternance -> 1, pas 3)' do
    a = fake_analysis(%w[la bɛ ʁo zi], %w[pa bel ro zi], groupes: [[0, 1, 1], [2, 3, 3]]) # [2,2]
    b = fake_analysis(%w[la bɛl ʁo], %w[pa bel ro], groupes: [[0, 0, 0], [1, 2, 2]]) # [1,2]
    sigs = [a, b, a, b].map { |v| Scansion::Rythme.signature_mesures(v) }
    expect(described_class.recurrence(sigs)).to eq(1) # tally max = 2 -> 2-1
  end
end

RSpec.describe Claudel::Criteres::MotifsRythmiques do
  let(:poem) do
    %w[a b c d].map { |w| fake_analysis([w], [w]) }
  end

  it 'explique son score : vers réguliers et signature dominante reprise, totaux = score brut' do
    sigs = { 0 => [3, 3], 1 => [2, 4], 2 => [3, 3], 3 => [3, 3] }
    allow(Scansion::Rythme).to receive(:signature_mesures) { |a| sigs[poem.index(a)] }
    motifs = described_class.expliquer(poem)
    rec = motifs.find { |m| m.type == :recurrence }
    expect(rec.signature).to eq([3, 3])
    expect(rec.vers).to eq([0, 2, 3])
    expect(rec.total).to eq(2.0)
    expect(motifs.select { |m| m.type == :vers }.map(&:vers)).to eq([[0], [2], [3]])
    attendu = described_class.scores_vers(sigs.values) + described_class.recurrence(sigs.values)
    expect(motifs.sum(&:total)).to eq(attendu)
  end

  it 'compte les accents de diction en partie : un groupe de 4 coupé 2 + 2 rapporte un peu plus' do
    syl = %w[di ʁɛk tə mɑ̃ dy mwɛ̃ la]
    entier = fake_analysis(syl, syl, groupes: [[0, 3, 3], [4, 6, 6]])
    coupe = entier.dup.tap { |a| a.diction = [1] }
    # groupes [4, 3] : 0 ; mesures fines [2, 2, 3] : 2, sans écho (le 3 n'est
    # pas un 2) ; 0,7 × 0 + 0,3 × 2
    expect(described_class.score_brut([entier], pas_min: 0)).to eq(0.0)
    expect(described_class.score_brut([coupe], pas_min: 0)).to be_within(1e-9).of(0.6)
    expect(described_class.score_brut([coupe], pas_min: 0, poids_diction: 0.0)).to eq(0.0)
    fin = described_class.expliquer([coupe], pas_min: 0).find(&:diction)
    expect(fin.signature).to eq([2, 2, 3])
    expect(fin.total).to be_within(1e-9).of(0.6)
  end

  it 'compte en entier l’écho d’un accent de diction avec la mesure d’un autre groupe (3 | 3, pas 2 | 2)' do
    syl = %w[pa ʁi ma tɛ̃ ʃɑ̃ te ʁɑ̃ tʁe tar]
    echo = fake_analysis(syl, syl, groupes: [[0, 5, 5], [6, 8, 8]]).tap { |a| a.diction = [2] }
    # groupes [6, 3] : 0 ; mesures fines (3 + 3) + 3 : 4, dont l'écho du
    # second 3 avec le groupe suivant ; 0,3 × 4 + 0,7 × 2
    expect(described_class.score_brut([echo], pas_min: 0)).to be_within(1e-9).of(2.6)
    fin = described_class.expliquer([echo], pas_min: 0).find(&:diction)
    expect(fin.total).to be_within(1e-9).of(2.6)
    # (2 + 2) + 2 + 2 : le 2 | 2 garde le poids des mesures fines, 0,7 × 2 + 0,3 × 6
    syl2 = %w[di ʁɛk tə mɑ̃ dy mwɛ̃ la myz]
    coupe = fake_analysis(syl2, syl2, groupes: [[0, 3, 3], [4, 5, 5], [6, 7, 7]]).tap { |a| a.diction = [1] }
    expect(described_class.score_brut([coupe], pas_min: 0)).to be_within(1e-9).of(3.2)
  end

  it 'pas de motif de récurrence si aucune signature ne revient' do
    sigs = { 0 => [1], 1 => [2], 2 => [3], 3 => [4] }
    allow(Scansion::Rythme).to receive(:signature_mesures) { |a| sigs[poem.index(a)] }
    expect(described_class.expliquer(poem)).to be_empty
  end
end

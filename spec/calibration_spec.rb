# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

RSpec.describe Claudel::Calibration do
  let(:corpus) do
    [
      [fake_analysis(%w[la bɛl], %w[pa bel]), fake_analysis(%w[ʁɛ bɛl], %w[ʁo bel])],
      [fake_analysis(%w[ʁɛʃ ʃɛʁ], %w[pa bel])],
      [fake_analysis(%w[la bɛ ʁo zi], %w[pa bel ro zi]), fake_analysis(%w[mi nu], %w[mi nu])]
    ]
  end
  let(:results) { corpus.map { |poem| Claudel.score(poem) } }
  let(:calibration) { described_class.ajuster(results) }

  it 'lit une calibration d’avant 0.9.2 (clé patterns_rythmiques) sous motifs_rythmiques' do
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'ancienne.json')
      calibration.sauvegarder(path)
      File.write(path, File.read(path).sub('"motifs_rythmiques"', '"patterns_rythmiques"'))
      ancienne = described_class.charger(path)
      expect(ancienne.stats.keys).to match_array(Claudel::Criteres.tous.map(&:cle))
      expect(ancienne.stats[:motifs_rythmiques]).to eq(calibration.stats[:motifs_rythmiques])
    end
  end

  it 'accepte encore l’ancienne clé patterns_rythmiques dans les poids' do
    poem = corpus.first
    ancien = Claudel.score(poem, config: { poids_criteres: { patterns_rythmiques: 0.0 } })
    nouveau = Claudel.score(poem, config: { poids_criteres: { motifs_rythmiques: 0.0 } })
    expect(ancien.criteres[:motifs_rythmiques][:poids]).to eq(0.0)
    expect(ancien.score).to eq(nouveau.score)
    expect(Claudel::Criteres::PatternsRythmiques).to eq(Claudel::Criteres::MotifsRythmiques)
  end

  it 'retient moyenne et écart-type (population) de la densité de chaque critère' do
    densities = results.map { |r| r.criteres[:rimes][:densite] }
    mean = densities.sum / densities.size
    sd = Math.sqrt(densities.sum { |d| (d - mean)**2 } / densities.size)
    expect(calibration.n).to eq(3)
    expect(calibration.stats.keys).to match_array(Claudel::Criteres.tous.map(&:cle))
    expect(calibration.stats[:rimes][:moyenne]).to be_within(1e-12).of(mean)
    expect(calibration.stats[:rimes][:ecart_type]).to be_within(1e-12).of(sd)
  end

  it 'retient les centiles de chaque densité et du score aux poids par défaut' do
    cents = calibration.stats[:rimes][:centiles]
    densities = results.map { |r| r.criteres[:rimes][:densite] }.sort
    expect(cents.size).to eq(101)
    expect(cents.first).to be_within(1e-6).of(densities.first)
    expect(cents.last).to be_within(1e-6).of(densities.last)
    expect(cents).to eq(cents.sort)
    expect(calibration.centiles_score.size).to eq(101)
    expect(described_class.ajuster(results, config: { poids_criteres: { rimes: 2.0 } }).centiles_score).to be_nil
  end

  it 'donne le rang centile d’une valeur ; une valeur partagée prend le milieu de sa plage' do
    cents = (0..100).map { |p| p < 40 ? 0.0 : (p - 40) / 60.0 } # 40 % du corpus à 0
    expect(described_class.rang_centile(cents, 0.0)).to eq(20.0) # centiles 0 à 40
    expect(described_class.rang_centile(cents, 0.5)).to eq(70.0)
    expect(described_class.rang_centile(cents, 0.505)).to be_within(1e-9).of(70.3)
    expect(described_class.rang_centile(cents, -1)).to eq(0.0)
    expect(described_class.rang_centile(cents, 2)).to eq(100.0)
  end

  it 'centile nil pour une calibration sans centiles (avant claudel 0.6)' do
    old = described_class.new(stats: { rimes: { moyenne: 0.1, ecart_type: 0.1 } }, n: 2, reglages: {})
    expect(old.centile(:rimes, 0.1)).to be_nil
    expect(old.centile_score(0.0)).to be_nil
  end

  it 'ignore les poèmes sans phones, refuse un corpus vide' do
    with_empty = results + [Claudel.score([])]
    expect(described_class.ajuster(with_empty).stats).to eq(calibration.stats)
    expect { described_class.ajuster([Claudel.score([])]) }.to raise_error(ArgumentError, /corpus vide/)
  end

  it 'centre-réduit une densité ; 0 si le critère est constant sur le corpus' do
    stats = { a: { moyenne: 0.2, ecart_type: 0.05 }, b: { moyenne: 0.1, ecart_type: 0.0 } }
    cal = described_class.new(stats: stats, n: 2, reglages: {})
    expect(cal.centrer_reduire(:a, 0.3)).to be_within(1e-12).of(2.0)
    expect(cal.centrer_reduire(:b, 0.5)).to eq(0.0)
    expect { cal.centrer_reduire(:zzz, 0.1) }.to raise_error(ArgumentError, /zzz absent/)
  end

  describe 'rythme rapporté à la longueur des vers' do
    # Résultats factices : densité de rythme = 0.02 + 0.04·ln(longueur) ± 0.005.
    def resultat(longueur, rythme, regime = nil)
      criteres = Claudel::Criteres.tous.to_h do |c|
        [c.cle, { densite: c.cle == :motifs_rythmiques ? rythme : 0.05, poids: 1.0, poids_defaut: true }]
      end
      Claudel::ResultatScore.new(total_phones: 100, criteres: criteres, longueur_vers: longueur, regime: regime)
    end

    let(:longueurs) { [4, 6, 8, 10, 12, 14] * 6 }
    let(:factices) do
      longueurs.each_with_index.map do |l, i|
        resultat(l.to_f, 0.02 + (0.04 * Math.log(l)) + ((i / 6).even? ? 0.005 : -0.005))
      end
    end
    let(:ajustee) { described_class.ajuster(factices) }

    it 'retient la pente sur ln(longueur) et centre-réduit la densité ajustée' do
      ajustement = ajustee.stats[:motifs_rythmiques][:ajustement_longueur]
      expect(ajustement[:pente]).to be_within(1e-3).of(0.04)
      expect(ajustement[:log_moyen]).to be_within(1e-4).of(longueurs.sum { |l| Math.log(l) } / longueurs.size)
      expect(ajustee.stats[:motifs_rythmiques][:ecart_type]).to be_within(2e-4).of(0.005)
      expect(ajustee.stats[:rimes]).not_to have_key(:ajustement_longueur)
      # vers courts et longs, chacun à la densité attendue pour sa longueur : z ≈ 0
      [4.0, 14.0].each do |l|
        expect(ajustee.centrer_reduire(:motifs_rythmiques, 0.02 + (0.04 * Math.log(l)), l)).to be_within(0.1).of(0.0)
      end
      expect(ajustee.centile(:motifs_rythmiques, 0.02 + (0.04 * Math.log(4)), 4.0)).to be_between(30, 70)
    end

    it 'en vers classique (majorité de poèmes de régime classique), le rythme n’est pas ajusté' do
      regimes = lambda do |n_classiques|
        factices.each_with_index.map { |r, i| r.dup.tap { _1.regime = i < n_classiques ? :classique : :contemporain } }
      end
      classique = described_class.ajuster(regimes.call(19))
      expect(classique.stats[:motifs_rythmiques]).not_to have_key(:ajustement_longueur)
      densites = factices.map { |r| r.criteres[:motifs_rythmiques][:densite] }
      expect(classique.stats[:motifs_rythmiques][:moyenne]).to be_within(1e-12).of(densites.sum / densites.size)
      expect(described_class.ajuster(regimes.call(18)).stats[:motifs_rythmiques]).to have_key(:ajustement_longueur)
    end

    describe 'normes par classe de mètre (vers classique)' do
      # 40 poèmes en octosyllabes (rythme 0.08 ± 0.01), 40 en alexandrins (0.12 ± 0.01)
      def corpus(n_courts, regime = :classique)
        courts = Array.new(n_courts) { |i| resultat(8.0, i.even? ? 0.09 : 0.07, regime) }
        courts + Array.new(40) { |i| resultat(12.0, i.even? ? 0.13 : 0.11, regime) }
      end
      let(:par_classe) { described_class.ajuster(corpus(40)) }

      it 'garde les statistiques de chaque classe, et lit un poème face à la sienne' do
        expect(par_classe.classes.transform_values { _1[:n] }).to eq(courts: 40, longs: 40)
        expect(par_classe.classes.dig(:courts, :stats, :motifs_rythmiques, :moyenne)).to be_within(1e-12).of(0.08)
        expect(par_classe.stats[:motifs_rythmiques][:moyenne]).to be_within(1e-12).of(0.10) # corpus entier
        # une ode dans la moyenne des odes, des alexandrins dans celle des alexandrins
        expect(par_classe.centrer_reduire(:motifs_rythmiques, 0.08, 8.0)).to be_within(1e-9).of(0.0)
        expect(par_classe.centrer_reduire(:motifs_rythmiques, 0.13, 12.0)).to be_within(1e-9).of(1.0)
        expect(par_classe.centrer_reduire(:motifs_rythmiques, 0.08))
          .to be_within(1e-9).of(-0.02 / Math.sqrt(0.0005)) # sans longueur : le corpus entier
        expect(par_classe.centile(:motifs_rythmiques, 0.09, 6.0)).to be > 70
        expect(par_classe.ecart_type(:motifs_rythmiques, 10.0)).to be_within(1e-12).of(0.01)
      end

      it 'se garde et se relit' do
        Dir.mktmpdir do |dir|
          path = File.join(dir, 'cal.json')
          par_classe.sauvegarder(path)
          expect(described_class.charger(path).classes).to eq(par_classe.classes)
        end
      end

      it 'pas de classes hors du vers classique, ni avec une classe de moins de 30 poèmes' do
        expect(described_class.ajuster(corpus(29)).classes).to be_nil
        expect(described_class.ajuster(corpus(40, :contemporain)).classes).to be_nil
      end
    end

    it 'sans longueur, ou sur un corpus trop petit ou d’une seule longueur, la densité telle quelle' do
      stat = ajustee.stats[:motifs_rythmiques]
      expect(ajustee.centrer_reduire(:motifs_rythmiques, 0.1)).to be_within(1e-12)
        .of((0.1 - stat[:moyenne]) / stat[:ecart_type])
      expect(described_class.ajuster(factices.first(29)).stats[:motifs_rythmiques])
        .not_to have_key(:ajustement_longueur)
      memes = Array.new(40) { |i| resultat(12.0, 0.1 + (i * 0.001)) }
      expect(described_class.ajuster(memes).stats[:motifs_rythmiques]).not_to have_key(:ajustement_longueur)
      expect(calibration.stats[:motifs_rythmiques]).not_to have_key(:ajustement_longueur) # 3 poèmes
    end

    it 'le score se sert de la longueur médiane des vers du poème' do
      vide = Scansion::Accents::Analyse.new(texte: '', syllabes: [], tokens: [], groupes: [], temps: [],
                                            accents_mots: [], avertissements: [])
      poeme = [fake_analysis(%w[la bɛl], %w[pa bel]), fake_analysis(%w[ʁɛ bɛl ʁo], %w[ʁo bel ro]),
               vide, fake_analysis(%w[mi nu ʁo zi], %w[mi nu ro zi])]
      result = Claudel.score(poeme, config: { calibration: ajustee })
      expect(result.longueur_vers).to eq(3.0)
      d = result.criteres[:motifs_rythmiques][:densite]
      expect(result.criteres[:motifs_rythmiques][:centre_reduit])
        .to be_within(1e-12).of(ajustee.centrer_reduire(:motifs_rythmiques, d, 3.0))
      expect(Claudel.score([]).longueur_vers).to be_nil
    end
  end

  it 'refuse à l’ajustement un réglage inconnu' do
    expect { described_class.ajuster(results, config: { proximite_lambdaa: 60 }) }
      .to raise_error(Claudel::ReglageInvalide, /réglage inconnu : proximite_lambdaa/)
  end

  it 'se sauve et se recharge à l’identique, réglages compris (sous-réglages inclus)' do
    config = { proximite_lambda: 60.0, poids_positions: { groupe: 0.3 },
               poids_criteres: { motifs_rythmiques: 2.0 } }
    cal = described_class.ajuster(results, config: config)
    expect(cal.reglages).not_to have_key(:poids_criteres) # les poids ne changent pas les densités
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'cal.json')
      cal.sauvegarder(path)
      loaded = described_class.charger(path)
      expect(loaded.stats).to eq(cal.stats)
      expect(loaded.n).to eq(3)
      expect(loaded.correspond?(config)).to be(true)
      expect(loaded.correspond?(config.merge(poids_criteres: {}))).to be(true)
      expect(loaded.correspond?({ proximite_lambda: 40.0 })).to be(false)
    end
  end

  it 'enregistre les réglages effectifs, défauts compris (un défaut modifié invalide la calibration)' do
    expect(calibration.reglages).to include(plateau_rime: 3, proximite_lambda: 40.0)
    stale = described_class.new(stats: calibration.stats, n: 3, reglages: calibration.reglages.except(:lambda_rime))
    expect(stale.correspond?({})).to be(false)
  end

  it 'note les accents de diction dans ses réglages : une calibration avec ne correspond pas à un score sans' do
    avec = Scansion.avec_diction { described_class.ajuster(results) }
    expect(avec.reglages).to include(diction: true, poids_diction: 0.3)
    expect(calibration.reglages).not_to include(:diction, :poids_diction)
    expect(avec.correspond?({})).to be(false)
    expect(Scansion.avec_diction { avec.correspond?({}) }).to be(true)
    expect(Scansion.avec_diction { calibration.correspond?({}) }).to be(false)
  end

  # Depuis la 0.9.1, les calibrations livrées sont faites avec les accents de
  # diction (regenerer_calibrations.rb --diction).
  it 'la calibration de référence livrée correspond aux réglages par défaut, accents de diction compris' do
    reference = described_class.reference
    expect(reference.n).to eq(13_512)
    expect(reference.stats.keys).to match_array(Claudel::Criteres.tous.map(&:cle))
    expect(Scansion.avec_diction { reference.correspond?({}) }).to be(true) # sinon : régénérer data/calibration.json
    expect(reference.correspond?({})).to be(false)
  end

  it 'refuse un fichier de calibration invalide' do
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'cal.json')
      File.write(path, '{"n": 3}')
      expect { described_class.charger(path) }.to raise_error(ArgumentError, /calibration invalide/)
      File.write(path, 'pas du json')
      expect { described_class.charger(path) }.to raise_error(ArgumentError, /calibration invalide/)
    end
  end

  it 'refuse une calibration mal formée au chargement, en disant ce qui ne va pas' do
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'cal.json')
      calibration.sauvegarder(path)
      bonne = JSON.parse(File.read(path))
      rythme_mal_ajuste = bonne.dig('stats', 'motifs_rythmiques').merge('ajustement_longueur' => { 'pente' => 'x' })
      rimes_a_rebours = bonne.dig('stats', 'rimes').merge('centiles' => bonne.dig('stats', 'rimes', 'centiles').reverse)
      {
        [1, 2] => /un objet JSON/,
        bonne.merge('n' => 0) => /n : un entier positif/,
        bonne.merge('stats' => [1, 2]) => /stats : un objet/,
        bonne.merge('stats' => {}) => /stats : un objet/,
        bonne.merge('stats' => bonne['stats'].merge('rimes' => { 'moyenne' => 0.1 })) => /rimes.ecart_type/,
        bonne.merge('stats' => bonne['stats'].merge('rimes' => { 'moyenne' => 'x', 'ecart_type' => 1 })) =>
          /rimes.moyenne/,
        bonne.merge('stats' => bonne['stats'].merge('rimes' => { 'moyenne' => 0.1, 'ecart_type' => -1 })) =>
          /rimes.ecart_type/,
        bonne.merge('stats' => bonne['stats'].merge('rimes' => rimes_a_rebours)) =>
          /rimes.centiles : 101 nombres croissants/,
        bonne.merge('centiles_score' => [1, 2]) => /centiles_score/,
        bonne.merge('reglages' => [1]) => /reglages : un objet/,
        bonne.merge('classes' => { 'courts' => { 'n' => 3, 'stats' => bonne['stats'] } }) => /classes : un objet/,
        bonne.merge('classes' => { 'courts' => { 'n' => 3, 'stats' => bonne['stats'] }, 'longs' => { 'n' => 0 } }) =>
          /n : un entier positif/,
        bonne.merge('stats' => bonne['stats'].merge('motifs_rythmiques' => rythme_mal_ajuste)) =>
          /motifs_rythmiques.ajustement_longueur/
      }.each do |contenu, message|
        File.write(path, JSON.generate(contenu))
        expect { described_class.charger(path) }.to raise_error(ArgumentError, /calibration invalide.*#{message}/)
      end
      File.write(path, JSON.generate(bonne))
      expect(described_class.charger(path).stats).to eq(calibration.stats)
    end
  end

  it 'charge les trois calibrations livrées' do
    Dir[File.join(File.dirname(described_class::CHEMIN_REFERENCE), 'calibration*.json')].each do |chemin|
      expect(described_class.charger(chemin).n).to be_positive
    end
  end

  describe 'Claudel.score avec config[:calibration]' do
    it 'combine les densités standardisées (moyenne des z pondérée par les poids)' do
      result = Claudel.score(corpus.first, config: { calibration: calibration })
      z = result.criteres.values.map { |c| c[:centre_reduit] }
      expect(result.calibre).to be(true)
      expect(z).to all(be_a(Float))
      poids = result.criteres.values.sum { |c| c[:poids] }
      expect(result.score).to be_within(1e-12).of(result.criteres.values.sum { |c|
        c[:poids] * c[:centre_reduit]
      } / poids)
    end

    it 'respecte les poids sur les z' do
      config = { calibration: calibration, poids_criteres: { echos: 0.0, insistances: 0.0, motifs_rythmiques: 0.0 } }
      result = Claudel.score(corpus.first, config: config)
      expect(result.score).to be_within(1e-12).of(result.criteres[:rimes][:centre_reduit])
    end

    it 'centre le corpus de calibration : score moyen ≈ 0' do
      scores = corpus.map { |poem| Claudel.score(poem, config: { calibration: calibration }).score }
      expect(scores.sum / scores.size).to be_within(1e-12).of(0.0)
    end

    it 'sans calibration : densités brutes, standardized nil' do
      result = Claudel.score(corpus.first)
      expect(result.calibre).to be(false)
      expect(result.criteres.values.map { |c| c[:centre_reduit] }).to all(be_nil)
    end
  end
end

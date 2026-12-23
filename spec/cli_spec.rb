# frozen_string_literal: true

require 'spec_helper'
require 'tempfile'
require 'tmpdir'
require 'stringio'

RSpec.describe 'CLI' do
  it '--version affiche la version' do
    expect { Claudel.lancer(['--version']) }.to output(/claudel \d+\.\d+\.\d+/).to_stdout
  end

  it 'sans fichier, affiche usage et échoue' do
    expect { Claudel.lancer(['--mode', 'auto']) }.to output(/usage:/).to_stderr
    expect { expect(Claudel.lancer([])).to eq(1) }.to output(/usage:/).to_stderr
  end

  it '--help affiche l’usage sur stdout et réussit' do
    expect { expect(Claudel.lancer(['--help'])).to eq(0) }.to output(/usage:/).to_stdout
  end

  it 'rejette une option inconnue au lieu de la prendre pour un fichier' do
    expect { expect(Claudel.lancer(['--zzz', 'poeme.txt'])).to eq(1) }
      .to output(/invalid option: --zzz.*usage:/m).to_stderr
  end

  it '--mode=v puis --mode v : la dernière valeur gagne, aucun argument pris pour un fichier' do
    expect(Claudel::CLI.analyser_arguments(%w[--mode=classique --mode contemporain f.txt]))
      .to include(mode: :contemporain, files: ['f.txt'])
  end

  it '--poids et --regler construisent une config imbriquée' do
    opts = Claudel::CLI.analyser_arguments(
      %w[--poids rimes=2.0,motifs_rythmiques=0.5 --regler poids_positions.groupe=0.3
         --regler proximite_lambda=60 --regler ignorer_syllabes_fonctionnelles=false f.txt]
    )
    expect(opts[:config]).to eq(poids_criteres: { rimes: 2.0, motifs_rythmiques: 0.5 },
                                poids_positions: { groupe: 0.3 }, proximite_lambda: 60,
                                ignorer_syllabes_fonctionnelles: false)
    expect(opts[:files]).to eq(['f.txt'])
  end

  it '--regler sans « =valeur » est une erreur d’usage' do
    expect(Claudel::CLI.analyser_arguments(['--regler', 'foo'])).to have_key(:error)
  end

  it 'refuse un réglage inconnu ou d’un autre genre avant de lire un fichier (usage, exit 1)' do
    expect(Scansion::Accents).not_to receive(:analyser_lignes)
    expect { expect(Claudel.lancer(%w[--regler proximite_lambdaa=60 poeme.txt])).to eq(1) }
      .to output(/claudel: réglage inconnu : proximite_lambdaa.*usage:/m).to_stderr
    expect { expect(Claudel.lancer(%w[--regler penalite_mot=false poeme.txt])).to eq(1) }
      .to output(/réglage penalite_mot : attendu un nombre, reçu false/).to_stderr
    expect { expect(Claudel.lancer(%w[--poids rime=2 poeme.txt])).to eq(1) }
      .to output(/critère inconnu dans poids_criteres : :rime/).to_stderr
  end

  it '--regler clé=nil désactive un réglage qui le permet' do
    expect(Claudel::CLI.analyser_arguments(%w[--regler lambda_rime=nil f.txt])[:config]).to eq(lambda_rime: nil)
    expect(Claudel::CLI.analyser_arguments(%w[--regler phones_min=nil f.txt])[:error]).to match(/phones_min/)
  end

  it '--registre parle fait tomber davantage de e caducs (vers contemporain)' do
    Tempfile.create(['poeme', '.txt']) do |f|
      f.write("correspondant un samedi\n")
      f.flush
      soutenu = Claudel.analyser(File.readlines(f.path, chomp: true), mode: :contemporain)
      parle = Claudel.analyser(File.readlines(f.path, chomp: true), mode: :contemporain, registre: :parle)
      expect(parle.first.syllabes.size).to eq(soutenu.first.syllabes.size - 1) # sam-di
      expect { expect(Claudel.lancer(['--mode', 'contemporain', '--registre', 'parle', f.path])).to eq(0) }
        .to output(/score/).to_stdout
    end
  end

  it '--nombres tous lit une année en chiffres, muette sans l’option' do
    expect(Claudel::CLI.analyser_arguments(%w[--nombres tous f.txt])).to include(nombres: :tous, files: ['f.txt'])
    expect(Claudel::CLI.analyser_arguments(['f.txt'])).not_to have_key(:nombres)
    expect { Claudel.lancer(['--nombres', 'zzz', 'poeme.txt']) }
      .to output(/invalid argument: --nombres zzz.*usage:/m).to_stderr
    Tempfile.create(['poeme', '.txt']) do |f|
      f.write("en 1852 nous partions\nen 1852 nous restions\n")
      f.flush
      phones = lambda do |argv|
        old = $stdout
        $stdout = StringIO.new
        Claudel.lancer(argv + [f.path])
        $stdout.string[/\(2 vers, (\d+) phones\)/, 1].to_i
      ensure
        $stdout = old
      end
      prudente = phones.call(%w[--mode contemporain])
      expect(prudente).to be_positive
      expect(phones.call(%w[--mode contemporain --nombres prudente])).to eq(prudente)
      expect(phones.call(%w[--mode contemporain --nombres tous])).to be > prudente
    end
  end

  it 'refuse un poème hors de portée à la lecture du fichier, avant toute scansion (exit 1)' do
    Tempfile.create(['soude', '.txt']) do |f|
      f.write("Dormirdanstonlitlongtemps jenrêvedepuisdesnuits\nDepuisquelquetempsjenrêve toujours\n")
      f.flush
      expect(Scansion::Accents).not_to receive(:analyser_lignes)
      expect { expect(Claudel.lancer([f.path])).to eq(1) }.to output(/soude.*mots soudés \(3 mots/).to_stderr
    end
  end

  it '--moyenne affiche la moyenne des scores sur plusieurs fichiers' do
    Tempfile.create(['a', '.txt']) do |fa|
      Tempfile.create(['b', '.txt']) do |fb|
        fa.puts 'la substance de mort'
        fb.puts 'le jour se leve sur les toits'
        fa.flush
        fb.flush
        expect { Claudel.lancer(['--moyenne', fa.path, fb.path]) }
          .to output(/== moyenne : 2 fichiers, score [\d.]+ \(médiane [\d.]+/).to_stdout
      end
    end
  end

  it '--poids change le score affiché' do
    Tempfile.create(['poeme', '.txt']) do |f|
      f.puts 'Pour qui sont ces serpents qui sifflent sur vos têtes ?' # insistance /s/ : critère :insistances > 0
      f.flush
      run = lambda do |argv|
        old = $stdout
        $stdout = StringIO.new
        Claudel.lancer(argv)
        $stdout.string[/score de densité phonétique : ([\d.]+)/, 1]
      ensure
        $stdout = old
      end
      default = run.call([f.path])
      weighted = run.call(['--poids', 'echos=0', f.path])
      expect(weighted.to_f).not_to eq(default.to_f)
    end
  end

  it 'un fichier introuvable n’interrompt pas les suivants (code de sortie 1)' do
    Tempfile.create(['poeme', '.txt']) do |f|
      f.puts 'la substance de mort'
      f.flush
      code = nil
      expect { code = Claudel.lancer(['absent.txt', f.path]) }
        .to output(/score de densité/).to_stdout
        .and output(/absent\.txt/).to_stderr
      expect(code).to eq(1)
    end
  end

  it 'rejette un --mode invalide ou sans valeur (ne mange pas le nom de fichier)' do
    expect { Claudel.lancer(['--mode', 'zzz', 'poeme.txt']) }
      .to output(/invalid argument: --mode zzz.*usage:/m).to_stderr
    expect { Claudel.lancer(['--mode']) }.to output(/usage:/).to_stderr
    expect { Claudel.lancer(['--mode=zzz', 'poeme.txt']) }
      .to output(/invalid argument: --mode.*usage:/m).to_stderr
  end

  it 'signale un fichier en échec sans interrompre les suivants (exit 1)' do
    Tempfile.create(['poeme', '.txt']) do |f|
      f.puts 'la substance de mort'
      f.flush
      expect { expect(Claudel.lancer([f.path, '/nonexistent.txt'])).to eq(1) }
        .to output(%r{claudel: /nonexistent\.txt : No such file or directory}).to_stderr
        .and output(/score de densité phonétique/).to_stdout
    end
  end

  it 'produit un rapport de densité phonétique pour un fichier' do
    Tempfile.create(['poeme', '.txt']) do |f|
      f.puts 'la substance de mort'
      f.puts 's additionne au vecu'
      f.flush
      expect { Claudel.lancer(['--mode', 'contemporain', f.path]) }
        .to output(/score de densité phonétique : [\d.]+/).to_stdout
    end
  end

  it '--repetitions détaille les répétitions identifiées' do
    Tempfile.create(['poeme', '.txt']) do |f|
      f.puts 'la substance de mort'
      f.puts 'la mort du substance' # rime approximative en fin de vers
      f.flush
      expect { Claudel.lancer(['--repetitions', f.path]) }
        .to output(/rimes et rimes internes.*échos.*insistances.*motifs rythmiques.*apport par vers/m).to_stdout
    end
  end

  describe '--calibrer / --calibration' do
    around do |example|
      Dir.mktmpdir do |dir|
        @dir = dir
        example.run
      end
    end

    let(:poems) do
      { 'a.txt' => "la substance de mort\nla mort du substance\n",
        'b.txt' => "s additionne au vecu\nle vent se leve\n" }.map do |name, text|
        File.join(@dir, name).tap { |path| File.write(path, text) }
      end
    end
    let(:cal) { File.join(@dir, 'cal.json') }

    it '--calibrer enregistre moyenne et écart-type par critère, sans rapport par fichier' do
      code = nil
      expect { code = Claudel.lancer(['--calibrer', cal, *poems]) }
        .to output(/calibration : 2 poèmes.*rimes\s+moyenne/m).to_stdout
      expect(code).to eq(0)
      expect(Claudel::Calibration.charger(cal).n).to eq(2)
    end

    it '--calibrer écarte un poème hors de portée (mots soudés) sans échouer' do
      soude = File.join(@dir, 'soude.txt')
      File.write(soude, "Dormirdanstonlitlongtemps jenrêvedepuisdesnuits\nDepuisquelquetempsjenrêve toujours\n")
      code = nil
      expect { code = Claudel.lancer(['--calibrer', cal, '--jobs', '1', *poems, soude]) }
        .to output(/calibration : 2 poèmes/).to_stdout.and output(/soude\.txt : écarté, mots soudés/).to_stderr
      expect(code).to eq(0)
    end

    it '--calibrer écarte un poème hors de portée avant de le scander : rien de lui dans le cache --analyses' do
      soude = File.join(@dir, 'soude.txt')
      File.write(soude, "Dormirdanstonlitlongtemps jenrêvedepuisdesnuits\nDepuisquelquetempsjenrêve toujours\n")
      analyses = File.join(@dir, 'analyses')
      expect { Claudel.lancer(['--calibrer', cal, '--jobs', '1', '--analyses', analyses, *poems, soude]) }
        .to output(/calibration : 2 poèmes/).to_stdout.and output(/soude\.txt : écarté, mots soudés/).to_stderr
      expect(Dir[File.join(analyses, '*.marshal')].size).to eq(poems.size)
    end

    it '--calibrer rapporte le rythme à la longueur des vers, en série comme réparti' do
      vers = ['la mer', 'le vent se lève', 'il faut tenter de vivre encore', 'le vent se lève il faut tenter de vivre']
      corpus = Array.new(Claudel::AjustementLongueur::N_MIN) do |i|
        File.join(@dir, "p#{i}.txt").tap { |path| File.write(path, "#{vers[i % 4]}\n#{vers[(i / 4) % 4]}\n") }
      end
      calibrer = lambda do |nom, jobs|
        File.join(@dir, "#{nom}.json").tap do |sortie|
          expect { Claudel.lancer(['--calibrer', sortie, '--jobs', jobs, *corpus]) }.to output.to_stdout
        end
      end
      serie = calibrer.call('serie', '1')
      expect(Claudel::Calibration.charger(serie).stats[:motifs_rythmiques]).to have_key(:ajustement_longueur)
      expect(File.read(calibrer.call('reparti', '3'))).to eq(File.read(serie))
    end

    it '--calibrer --nombres tous calibre en lisant tous les nombres, en série comme réparti' do
      annee = File.join(@dir, 'annee.txt')
      File.write(annee, "en 1852 nous partions\nen 1852 nous restions\n")
      calibrer = lambda do |nom, *options|
        File.join(@dir, "#{nom}.json").tap do |sortie|
          expect { Claudel.lancer(['--calibrer', sortie, *options, *poems, annee]) }.to output.to_stdout
        end
      end
      prudente = calibrer.call('prudente', '--jobs', '1')
      tous = calibrer.call('tous', '--jobs', '1', '--nombres', 'tous')
      reparti = calibrer.call('reparti', '--jobs', '3', '--nombres', 'tous')
      expect(File.read(reparti)).to eq(File.read(tous))
      expect(File.read(tous)).not_to eq(File.read(prudente))
    end

    it '--calibrer --diction calibre avec les accents de diction, en série comme réparti, cache à part' do
      analyses = File.join(@dir, 'analyses')
      calibrer = lambda do |nom, *options|
        File.join(@dir, "#{nom}.json").tap do |sortie|
          expect do
            Claudel.lancer(['--calibrer', sortie, '--analyses', analyses, *options, *poems])
          end.to output.to_stdout
        end
      end
      sans = calibrer.call('sans', '--jobs', '1')
      avec = calibrer.call('avec', '--jobs', '1', '--diction')
      reparti = calibrer.call('reparti', '--jobs', '3', '--diction')
      expect(File.read(reparti)).to eq(File.read(avec))
      expect(JSON.parse(File.read(avec))['reglages']).to include('diction' => true)
      expect(JSON.parse(File.read(sans))['reglages']).not_to have_key('diction')
      expect(Dir[File.join(analyses, '*.marshal')].size).to eq(2 * poems.size)
      expect { Claudel.lancer(['--calibration', avec, poems.first]) }
        .to output.to_stdout.and output(/calculée avec d'autres réglages/).to_stderr
      expect { Claudel.lancer(['--diction', '--calibration', avec, poems.first]) }
        .to output.to_stdout.and output('').to_stderr
    end

    it '--liste lit les chemins des poèmes dans un fichier, un par ligne' do
      liste = File.join(@dir, 'liste.txt')
      File.write(liste, "#{poems.join("\n")}\n\n")
      directe = File.join(@dir, 'directe.json')
      par_liste = File.join(@dir, 'par_liste.json')
      expect { Claudel.lancer(['--calibrer', directe, '--jobs', '1', *poems]) }.to output.to_stdout
      expect { Claudel.lancer(['--calibrer', par_liste, '--jobs', '1', '--liste', liste]) }.to output.to_stdout
      expect(JSON.parse(File.read(par_liste))).to eq(JSON.parse(File.read(directe)))
      expect { expect(Claudel.lancer(['--liste', File.join(@dir, 'absente.txt')])).to eq(1) }.to output.to_stderr
    end

    it '--calibrer donne la même calibration en série et réparti (--jobs), avec ou sans cache' do
      serie = File.join(@dir, 'serie.json')
      reparti = File.join(@dir, 'reparti.json')
      analyses = File.join(@dir, 'analyses')
      expect { Claudel.lancer(['--calibrer', serie, '--jobs', '1', *poems]) }.to output.to_stdout
      2.times do # le second tour relit le cache
        expect { Claudel.lancer(['--calibrer', reparti, '--jobs', '3', '--analyses', analyses, *poems]) }
          .to output.to_stdout
        expect(File.read(reparti)).to eq(File.read(serie))
      end
      expect(Dir[File.join(analyses, '*.marshal')].size).to eq(poems.size)
    end

    it '--calibration affiche le score calibré et le z de chaque critère' do
      expect { Claudel.lancer(['--calibrer', cal, *poems]) }.to output.to_stdout
      expect { expect(Claudel.lancer(['--calibration', cal, poems.first])).to eq(0) }
        .to output(/calibré, en écarts-types\) : [+-]\d\.\d{3}.*z [+-]\d\.\d{2}/m).to_stdout
    end

    it '--diction --calibration reference utilise la calibration livrée, sans avertissement' do
      expect { expect(Claudel.lancer(['--diction', '--calibration', 'reference', poems.first])).to eq(0) }
        .to output(/calibré, en écarts-types/).to_stdout.and output('').to_stderr
    end

    it '--calibration reference sans --diction avertit : la calibration livrée est faite avec' do
      expect { expect(Claudel.lancer(['--calibration', 'reference', poems.first])).to eq(0) }
        .to output(/calibré, en écarts-types/).to_stdout.and output(/autres réglages/).to_stderr
    end

    it '--calibration avertit si les réglages diffèrent de ceux de la calibration' do
      expect { Claudel.lancer(['--calibrer', cal, *poems]) }.to output.to_stdout
      expect { Claudel.lancer(['--calibration', cal, '--regler', 'proximite_lambda=60', poems.first]) }
        .to output(/calibré/).to_stdout.and output(/autres réglages/).to_stderr
    end

    it 'échoue proprement : calibration introuvable, ou les deux options ensemble' do
      expect { expect(Claudel.lancer(['--calibration', cal, poems.first])).to eq(1) }
        .to output(/No such file/).to_stderr
      expect { expect(Claudel.lancer(['--calibrer', cal, '--calibration', cal, poems.first])).to eq(1) }
        .to output(/exclusifs/).to_stderr
    end
  end
end

RSpec.describe 'CLI : cas limites' do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  def fichier(nom, texte)
    File.join(@dir, nom).tap { |chemin| File.write(chemin, texte) }
  end

  it 'un poème sans son n’a pas de score, calibré ou non, et ne compte pas dans --moyenne' do
    vide = fichier('vide.txt', "***\n—\n")
    poeme = fichier('p.txt', "la substance de mort\n")
    expect { expect(Claudel.lancer([vide])).to eq(0) }.to output(/score de densité phonétique : aucun/).to_stdout
    expect { expect(Claudel.lancer(['--diction', '--calibration', 'reference', vide])).to eq(0) }
      .to output(/score de densité phonétique : aucun.*rimes/m).to_stdout
    expect { Claudel.lancer(['--moyenne', vide, poeme]) }.to output(/== moyenne : 1 fichiers/).to_stdout
  end

  it '--moyenne : la médiane d’un nombre pair de scores est la moyenne des deux du milieu' do
    a = fichier('a.txt', "la substance de mort\n")
    b = fichier('b.txt', "Pour qui sont ces serpents qui sifflent sur vos têtes ?\n")
    expect { Claudel.lancer(['--moyenne', a, b]) }.to output(/score ([\d.]+) \(médiane \1,/).to_stdout
  end

  it '--liste ignore les espaces en fin de ligne' do
    poeme = fichier('p.txt', "la substance de mort\n")
    liste = fichier('liste.txt', "#{poeme}  \r\n\n")
    expect { expect(Claudel.lancer(['--liste', liste])).to eq(0) }.to output(/score de densité/).to_stdout
  end

  it '--regler lit aussi « .5 » et « 1e-3 »' do
    opts = Claudel::CLI.analyser_arguments(%w[--regler proximite_lambda=.5 --regler saturation=1e-3 f.txt])
    expect(opts[:config]).to eq(proximite_lambda: 0.5, saturation: 0.001)
  end

  it '--jobs sans --calibrer avertit ; --analyses sert aussi aux rapports' do
    poeme = fichier('p.txt', "la substance de mort\n")
    analyses = File.join(@dir, 'analyses')
    sorties = Array.new(2) do
      sortie = nil
      expect { sortie = capture_stdout { Claudel.lancer(['--jobs', '2', '--analyses', analyses, poeme]) } }
        .to output(/--jobs ne sert qu’à --calibrer/).to_stderr
      sortie
    end
    expect(sorties.uniq.size).to eq(1)
    expect(Dir[File.join(analyses, '*.marshal')].size).to eq(1)
  end

  it '--calibrer sans aucun poème qui ait des sons n’écrit rien et le dit' do
    vide = fichier('vide.txt', "***\n")
    cal = File.join(@dir, 'cal.json')
    expect { expect(Claudel.lancer(['--calibrer', cal, '--jobs', '1', vide])).to eq(1) }
      .to output(/aucun poème n'a pu être scoré/).to_stderr
    expect(File.exist?(cal)).to be(false)
  end

  it '--calibration refuse un fichier mal formé sans planter (exit 1, message)' do
    poeme = fichier('p.txt', "la substance de mort\n")
    cal = fichier('cal.json', '[1, 2]')
    expect { expect(Claudel.lancer(['--calibration', cal, poeme])).to eq(1) }
      .to output(/calibration invalide.*un objet JSON/).to_stderr
  end

  def capture_stdout
    ancienne = $stdout
    $stdout = StringIO.new
    yield
    $stdout.string
  ensure
    $stdout = ancienne
  end
end

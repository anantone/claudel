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
    expect(Claudel.analyser_arguments(%w[--mode=classique --mode contemporain f.txt]))
      .to include(mode: :contemporain, files: ['f.txt'])
  end

  it '--poids et --regler construisent une config imbriquée' do
    opts = Claudel.analyser_arguments(
      %w[--poids rimes=2.0,patterns_rythmiques=0.5 --regler poids_positions.groupe=0.3
         --regler proximite_lambda=60 --regler penalite_mot=false f.txt]
    )
    expect(opts[:config]).to eq(poids_criteres: { rimes: 2.0, patterns_rythmiques: 0.5 },
                                poids_positions: { groupe: 0.3 }, proximite_lambda: 60, penalite_mot: false)
    expect(opts[:files]).to eq(['f.txt'])
  end

  it '--regler sans « =valeur » est une erreur d’usage' do
    expect(Claudel.analyser_arguments(['--regler', 'foo'])).to have_key(:error)
  end

  it '--registre parle fait tomber davantage de e caducs (vers contemporain)' do
    Tempfile.create(['poeme', '.txt']) do |f|
      f.write("correspondant parfaitement\n")
      f.flush
      soutenu = Claudel.analyser(File.readlines(f.path, chomp: true), mode: :contemporain)
      parle = Claudel.analyser(File.readlines(f.path, chomp: true), mode: :contemporain, registre: :parle)
      expect(parle.first.syllabes.size).to eq(soutenu.first.syllabes.size - 1) # paʁ-fɛt-mɑ̃
      expect { expect(Claudel.lancer(['--mode', 'contemporain', '--registre', 'parle', f.path])).to eq(0) }
        .to output(/score/).to_stdout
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
      f.puts 'Pour qui sont ces serpents qui sifflent sur vos têtes ?' # insistance /s/ : critère 1 > 0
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
        .to output(/rimes et rimes internes.*échos.*insistances.*patterns rythmiques.*apport par vers/m).to_stdout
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

    it '--calibration reference utilise la calibration livrée, sans avertissement' do
      expect { expect(Claudel.lancer(['--calibration', 'reference', poems.first])).to eq(0) }
        .to output(/calibré, en écarts-types/).to_stdout.and output('').to_stderr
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

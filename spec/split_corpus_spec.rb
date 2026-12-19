# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'
require_relative '../script/split_corpus'

RSpec.describe SplitCorpus do
  it '--poemes N coupe aux suites d’au moins N lignes vides (pas aux plus courtes)' do
    text = "a\n\nb\n\n\nc\n\n\n\nd\ne\n"
    expect(described_class.unites(text, mode: :poemes, n: 3)).to eq([%w[a b c], %w[d e]])
  end

  it '--blocs N découpe en blocs pleins, après le titre (--sans-titre)' do
    text = (['Titre'] + (1..7).map { |i| "v#{i}" }).join("\n")
    expect(described_class.unites(text, mode: :blocs, n: 3, sans_titre: true))
      .to eq([%w[v1 v2 v3], %w[v4 v5 v6]])
  end

  it 'écrit une unité par fichier et applique --exclure' do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, 'piece.txt'), "T\nv1\nv2\nv3\nv4\n")
      File.write(File.join(dir, 'piece-64.txt'), "T\nx1\nx2\n")
      out = File.join(dir, 'out')
      argv = ['--blocs', '2', '--sans-titre', '--exclure', '-\d\d\.txt\z', '-o', out, *Dir["#{dir}/*.txt"]]
      expect { described_class.lancer(argv) }.to output(/1 sources -> 2 unités/).to_stdout
      expect(Dir.children(out).sort).to eq(%w[piece-001.txt piece-002.txt])
      expect(File.read(File.join(out, 'piece-002.txt'))).to eq("v3\nv4\n")
    end
  end

  it 'refuse deux sources de même nom (leurs unités s’écraseraient) et un N nul' do
    Dir.mktmpdir do |dir|
      sources = %w[a b].map do |sous|
        FileUtils.mkdir_p(File.join(dir, sous))
        File.join(dir, sous, 'phedre.txt').tap { |f| File.write(f, "v1\nv2\n") }
      end
      out = File.join(dir, 'out')
      expect { described_class.analyser(['-o', out, *sources]) }
        .to raise_error(SystemExit).and output(/sources de même nom.*phedre/).to_stderr
      expect { described_class.analyser(['--blocs', '0', '-o', out, sources.first]) }
        .to raise_error(OptionParser::InvalidArgument, /--blocs 0/)
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'
require 'open3'
require 'rbconfig'
require 'tempfile'

# Hors d'une locale UTF-8 (LANG=C : cron, service, conteneur nu), Ruby lit les
# fichiers en US-ASCII et refuse le premier accent. Le gem lit en UTF-8 les
# poèmes et ses propres données, quelle que soit la locale : ces specs le
# lancent dans un sous-processus en locale C et attendent le résultat d'ici.
RSpec.describe 'hors d’une locale UTF-8' do
  racine = File.expand_path('..', __dir__)
  poeme = File.join(racine, 'spec', 'fixtures', 'poemes', 'verlaine_chanson_d_automne.txt')
  locale_c = { 'LC_ALL' => 'C', 'LANG' => 'C' }

  # @return [Array(Integer, String)] code de sortie et sortie de `ruby args`
  define_method(:ruby) do |env, *args|
    sortie, statut = Open3.capture2e(env, RbConfig.ruby, '-I', File.join(racine, 'lib'), *args)
    [statut.exitstatus, sortie]
  end

  it 'la ligne de commande donne le même rapport, calibration et détail compris' do
    args = [File.join(racine, 'bin', 'claudel'), '--repetitions', '--calibration', 'reference', poeme]
    code, rapport = ruby({}, *args)
    expect(code).to eq(0)
    expect(rapport).to include('score de densité phonétique')
    expect(ruby(locale_c, *args)).to eq([code, rapport])
  end

  it 'la bibliothèque donne le même score' do
    vers = File.readlines(poeme, chomp: true, encoding: Encoding::UTF_8).map(&:strip).reject(&:empty?)
    script = 'require "claudel"; ' \
             'vers = File.readlines(ARGV[0], chomp: true, encoding: "UTF-8").map(&:strip).reject(&:empty?); ' \
             'puts Encoding.default_external, Claudel.score(vers).score'
    code, sortie = ruby(locale_c, '-e', script, poeme)
    expect(code).to eq(0), sortie
    expect(sortie.lines.map(&:chomp)).to eq(['US-ASCII', Claudel.score(vers).score.to_s])
  end

  it 'dit à quelle ligne un fichier n’est pas de l’UTF-8, au lieu d’un message de Ruby' do
    Tempfile.create(['latin1', '.txt']) do |f|
      f.binmode
      f.write("Les sanglots longs\nL\xE9ger comme un souffle\n".b)
      f.close
      expect { expect(Claudel.lancer([f.path])).to eq(1) }
        .to output(/ligne 2 : pas de l'UTF-8 valide/).to_stderr
    end
  end
end

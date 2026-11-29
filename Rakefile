# frozen_string_literal: true

require 'rspec/core/rake_task'
require 'rubocop/rake_task'

RSpec::Core::RakeTask.new(:spec)
RuboCop::RakeTask.new

task default: %i[spec rubocop]

# Normes des sons et calibrations d'exemple de data/ (voir data/README.md). Les corpus ne sont
# pas dans le dépôt : CORPUS_DIR pointe sur le dossier qui contient samples/,
# chatiments.txt et racine_txt/ (défaut : poems/ruby, deux niveaux au-dessus).
desc 'Régénère les normes des sons et les calibrations de data/ (CORPUS_DIR=…)'
task :calibrations do
  require 'tmpdir'
  corpus = File.expand_path(ENV.fetch('CORPUS_DIR', '../..'), __dir__)
  split = ['ruby', 'script/split_corpus.rb']
  claudel = ['ruby', '-Ilib', 'bin/claudel']
  Rake::FileUtilsExt.verbose_flag = false
  Dir.mktmpdir do |tmp|
    sh(*split, '--poems', '3', '-o', "#{tmp}/chatiments", File.join(corpus, 'chatiments.txt'))
    sh(*split, '--blocks', '20', '--skip-title', '--exclude', '-\d\d\.txt\z', '-o', "#{tmp}/racine",
       *Dir[File.join(corpus, 'racine_txt/*.txt')])
    samples = File.join(corpus, 'samples/*.txt')

    # d'abord les normes des sons (grappes du critère 1), sur les trois corpus
    sh('ruby', '-Ilib', 'script/normes_sons.rb', '-o', 'data/normes_sons.json', '--corpus', samples,
       '--corpus', "#{tmp}/chatiments/*.txt", '--corpus', "#{tmp}/racine/*.txt")

    sh(*claudel, '--calibrate', 'data/calibration.json', *Dir[samples])
    sh(*claudel, '--calibrate', 'data/calibration_chatiments.json', *Dir["#{tmp}/chatiments/*.txt"])
    sh(*claudel, '--calibrate', 'data/calibration_racine.json', *Dir["#{tmp}/racine/*.txt"])
  end
end

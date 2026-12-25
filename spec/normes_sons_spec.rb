# frozen_string_literal: true

require 'spec_helper'
require 'json'
require 'open3'
require 'rbconfig'
require 'tmpdir'

# script/normes_sons.rb, lancé comme on le lance : dans un processus à part.
# La loi nulle est tirée à chaque fois : avec peu de fenêtres (--tirages), pour ne pas attendre.
RSpec.describe 'script/normes_sons.rb' do
  racine = File.expand_path('..', __dir__)

  it 'écrit les normes de deux corpus, laisse de côté un fichier en échec (code 1)' do
    Dir.mktmpdir do |dir|
      ecrire = ->(nom, texte) { File.join(dir, nom).tap { |f| File.binwrite(f, texte) } }
      ecrire.call('a1.txt', "Pour qui sont ces serpents\nqui sifflent sur vos têtes\n")
      ecrire.call('a2.txt', "Les sanglots longs\ndes violons\n")
      b = [ecrire.call('b1.txt', "la substance de mort\n"), ecrire.call('mauvais.txt', "caf\xE9 noir\n")]
      liste = ecrire.call('liste.txt', "#{b.join("  \n")}\n")
      sortie = File.join(dir, 'normes.json')
      # la même scansion que les specs (spec_helper.rb)
      inclure = [File.join(racine, 'lib'), (SCANSION_LOCALE if SCANSION_DU_DEPOT)].compact.flat_map { |d| ['-I', d] }
      commande = [RbConfig.ruby, *inclure, File.join(racine, 'script/normes_sons.rb'), '-o', sortie,
                  '--jobs', '1', '--tirages', '50',
                  '--corpus', File.join(dir, 'a*.txt'), '--liste', liste]
      out, err, statut = Open3.capture3({ 'LC_ALL' => 'C.UTF-8' }, *commande)
      expect(statut.exitstatus).to eq(1), err
      expect(err).to match(/mauvais\.txt/).and match(/1 fichiers en échec/)
      expect(out).to match(/normes des sons : 2 \+ 1 poèmes/)
      normes = JSON.parse(File.read(sortie))
      expect(normes.keys).to include('voyelle', 'consonne', 'null', 't_min', 'entrelacs')
      expect(normes['voyelle'].values.sum).to be <= 1.0 + 1e-6
    end
  end
end

# frozen_string_literal: true

require 'open3'
require 'rubygems/package'
require 'tmpdir'

# Vérifications à faire avant de publier le gem (rake avant_publication).
# Rien n'est publié ni modifié : les specs passent sous chaque Ruby que le
# gemspec accepte et qui est installé (autres_ruby.rake), puis le paquet est construit, installé
# et essayé dans un dossier temporaire, hors du dépôt et hors de Bundler, pour
# voir ce que verra celui qui fait `gem install claudel`.
module AvantPublication
  RACINE = File.expand_path('..', __dir__)

  # Une étape qui échoue : le message dit pourquoi.
  class Echec < StandardError; end

  module_function

  # @return [Boolean] toutes les étapes ont réussi
  def lancer
    resultats = Dir.mktmpdir('claudel-publication-') do |tmp|
      etapes_du_depot.merge(Paquet.etapes(tmp)).map { |nom, verification| etape(nom, &verification) }
    end
    resultats.each do |nom, ok, detail|
      puts format('%<etat>-4s %<nom>-32s %<detail>s', etat: ok ? 'ok' : 'NON', nom: nom, detail: detail)
    end
    resultats.all? { |_, ok, _| ok }
  end

  def etapes_du_depot
    { 'specs' => -> { suite(/examples?, /, 'bundle', 'exec', 'rspec') },
      'specs sous la scansion publiée' => -> { specs_scansion_publiee },
      'specs sous les autres Ruby' => -> { AutresRuby.verifier },
      'RuboCop' => -> { suite(/inspected/, 'bundle', 'exec', 'rubocop') },
      'dépôt' => -> { verifier_depot },
      'journal des modifications' => -> { verifier_journal } }
  end

  # @return [Array(String, Boolean, String)] nom, réussite, détail
  def etape(nom)
    [nom, true, yield.to_s]
  rescue Echec, AutresRuby::Echec, SystemCallError => e
    [nom, false, e.message]
  end

  # Les specs avec le gem scansion installé (le plus récent : publiez-le et
  # installez-le d'abord), celui qu'aura qui installe claudel, et non la
  # source voisine que charge spec_helper.rb (SCANSION=publiee) ; hors de
  # Bundler, dont le Gemfile prend ../scansion. Le détail dit quelle version.
  def specs_scansion_publiee
    env = { 'SCANSION' => 'publiee' }
    Paquet.hors_bundler do
      version = commande(RbConfig.ruby, '-e', 'require "scansion"; print Scansion::VERSION', env: env)
      bilan = suite(/examples?, /, RbConfig.ruby, Gem.bin_path('rspec-core', 'rspec'), env: env)
      "scansion #{version}#{note_scansion_du_depot(version)} : #{bilan}"
    end
  end

  # Le dépôt voisin plus récent que le gem installé : la version publiée
  # n'est peut-être pas celle qu'on vient d'essayer.
  def note_scansion_du_depot(installee)
    fichier = File.expand_path('../scansion/lib/scansion/version.rb', RACINE)
    du_depot = File.exist?(fichier) && File.read(fichier)[/VERSION = '([^']+)'/, 1]
    return '' unless du_depot && Gem::Version.new(du_depot) > Gem::Version.new(installee)

    " (le dépôt voisin est en #{du_depot} : `gem install scansion` si elle est publiée)"
  end

  # Specs ou RuboCop : la ligne de bilan (celle qui porte +motif+), en succès comme en échec.
  def suite(motif, *, env: {})
    sortie, statut = Open3.capture2e(env, *, chdir: RACINE)
    bilan = sortie.lines.grep(motif).last.to_s.strip
    raise Echec, bilan.empty? ? sortie.lines.last.to_s.strip : bilan unless statut.success?

    bilan
  end

  # Lance une commande dans le dépôt ; sa sortie, ou Echec avec ses dernières lignes.
  def commande(*, env: {}, dossier: RACINE)
    sortie, statut = Open3.capture2e(env, *, chdir: dossier)
    raise Echec, sortie.lines.last(3).join(' ').strip unless statut.success?

    sortie
  end

  def verifier_depot
    sales = commande('git', 'status', '--porcelain').lines
    raise Echec, "#{sales.size} fichiers modifiés ou non suivis : à valider avant de publier" if sales.any?

    'rien à valider'
  end

  # La version à publier a sa section datée, et plus rien n'attend sous « Non publié ».
  def verifier_journal
    titres = File.readlines(File.join(RACINE, 'CHANGELOG.md')).grep(/^## /).map(&:strip)
    raise Echec, 'section « Non publié » : à dater et numéroter avant de publier' if titres.first.include?('Non publié')
    raise Echec, "pas de section pour la version #{version}" unless titres.first.include?(version)

    titres.first
  end

  def gemspec
    @gemspec ||= Gem::Specification.load(File.join(RACINE, 'claudel.gemspec'))
  end

  def version = gemspec.version.to_s

  # Le paquet : construit, vérifié, installé à part, essayé.
  module Paquet
    POEME = File.join(RACINE, 'spec', 'fixtures', 'poemes', 'verlaine_chanson_d_automne.txt')
    # Ce que le paquet doit contenir, en plus de lib/**/*.rb.
    ATTENDUS = %w[bin/claudel LICENSE README.md CHANGELOG.md data/README.md data/calibration.json
                  data/calibration_moderne.json data/calibration_classique.json data/normes_sons.json
                  script/split_corpus.rb script/normes_sons.rb].freeze
    # Sans locale UTF-8 (cron, service, conteneur nu), Ruby lit les fichiers en US-ASCII.
    LOCALE_C = { 'LC_ALL' => 'C', 'LANG' => 'C' }.freeze

    module_function

    def etapes(tmp)
      paquet = File.join(tmp, 'claudel.gem')
      { 'construction du paquet' => -> { construire(paquet) },
        'contenu du paquet' => -> { verifier_contenu(paquet) },
        'installation hors du dépôt' => -> { installer(paquet, tmp) },
        'exécution du gem installé' => -> { essayer(tmp) } }
    end

    def construire(paquet)
      sortie = AvantPublication.commande('gem', 'build', 'claudel.gemspec', '--output', paquet)
      avertissements = sortie.lines.grep(/WARNING/).map(&:strip)
      raise Echec, avertissements.join(' ; ') if avertissements.any?

      "claudel #{AvantPublication.version}"
    end

    def verifier_contenu(paquet)
      contenu = Gem::Package.new(paquet).contents
      manquants = (Dir.chdir(RACINE) { Dir['lib/**/*.rb'] } + ATTENDUS) - contenu
      raise Echec, "manquent : #{manquants.join(', ')}" if manquants.any?

      intrus = contenu.grep(%r{\A(spec|rakelib|lab)/})
      raise Echec, "de trop : #{intrus.join(', ')}" if intrus.any?

      "#{contenu.size} fichiers"
    end

    # Installe le paquet dans tmp/gems ; ses dépendances sont celles déjà installées.
    def installer(paquet, tmp)
      lancer(tmp, 'gem', 'install', '--local', '--no-document', paquet)
      'installé avec les dépendances déjà présentes'
    end

    def essayer(tmp)
      claudel = File.join(tmp, 'gems', 'bin', 'claudel')
      attendre('claudel --version', lancer(tmp, claudel, '--version').strip == "claudel #{AvantPublication.version}")
      essayer_rapport(tmp, claudel)
      # le gem chargé par require est bien celui qu'on vient d'installer
      script = 'require "claudel"; puts $LOADED_FEATURES.grep(%r{claudel/version}).first'
      attendre('require "claudel"', lancer(tmp, 'ruby', '-e', script).start_with?(File.realpath(tmp)))
      'version, rapport (aussi en locale C), calibration livrée, require'
    end

    # Le rapport d'un poème, calibré ou non, et le même hors d'une locale UTF-8.
    def essayer_rapport(tmp, claudel)
      rapport = lancer(tmp, claudel, POEME)
      attendre('le rapport d’un poème', rapport.include?('score de densité phonétique'))
      attendre('le même rapport en locale C', lancer(tmp, claudel, POEME, env: LOCALE_C) == rapport)
      attendre('la calibration livrée', lancer(tmp, claudel, '--calibration', 'reference', POEME).include?('calibré'))
    end

    def attendre(quoi, obtenu)
      raise Echec, "#{quoi} : résultat inattendu" unless obtenu
    end

    # Lance une commande hors de Bundler et hors du dépôt, avec les gems de tmp/gems d'abord.
    def lancer(tmp, *args, env: {})
      gems = File.join(tmp, 'gems')
      chemins = { 'GEM_HOME' => gems, 'GEM_PATH' => [gems, *Gem.path].join(File::PATH_SEPARATOR), 'RUBYLIB' => nil }
      hors_bundler { AvantPublication.commande(*args, env: chemins.merge(env), dossier: tmp) }
    end

    def hors_bundler(&)
      defined?(Bundler) ? Bundler.with_unbundled_env(&) : yield
    end
  end
end

desc 'Vérifie le gem avant de le publier (specs, RuboCop, paquet, installation à part) ; ne publie rien'
task :avant_publication do
  exit(1) unless AvantPublication.lancer
end

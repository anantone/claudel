# frozen_string_literal: true

require_relative 'lib/claudel/version'

Gem::Specification.new do |spec|
  spec.name          = 'claudel'
  spec.version       = Claudel::VERSION
  spec.authors       = ['anantone']
  spec.summary       = 'Modélisation numérique de la densité phonétique par poème, à partir de scansion'
  spec.description   = 'claudel consomme les caractéristiques mesurables du gem ' \
                       'scansion (syllabes IPA, groupes rythmiques, accents, signature ' \
                       'rythmique) et calcule un score global de densité phonétique ' \
                       'par poème : rimes, échos de syllabes, assonances et allitérations, ' \
                       'patterns rythmiques, calibrés sur des corpus de référence.'
  spec.homepage      = 'https://github.com/anantone/claudel'
  spec.license       = 'AGPL-3.0-or-later'
  spec.required_ruby_version = '>= 3.3'
  spec.metadata['rubygems_mfa_required'] = 'true'
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata['bug_tracker_uri'] = "#{spec.homepage}/issues"
  spec.metadata['documentation_uri'] = 'https://rubydoc.info/gems/claudel'

  spec.files         = Dir['lib/**/*.rb'] + Dir['data/**/*.{json,md}'] +
                       %w[script/split_corpus.rb script/normes_sons.rb LICENSE README.md CHANGELOG.md .yardopts]
  spec.bindir        = 'bin'
  spec.executables   = ['claudel']
  spec.require_paths = ['lib']

  spec.add_dependency 'scansion', '~> 4.10'
end

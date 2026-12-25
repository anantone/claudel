# frozen_string_literal: true

source 'https://rubygems.org'

gemspec

# développement contre la source locale de scansion (dépôt voisin, souvent en avance sur rubygems)
gem 'scansion', path: '../scansion'

# et contre celle de phonemizer_ffi, dont scansion dépend, si elle est là ; sinon la version publiée
phonemizer_ffi = File.expand_path('../../../NLP/phonemizer_ffi', __dir__)
gem 'phonemizer_ffi', path: phonemizer_ffi if File.directory?(phonemizer_ffi)

group :development do
  gem 'rake', '~> 13.0'
  gem 'rspec', '~> 3.13'
  gem 'rubocop', '~> 1.92', require: false
  gem 'yard', '~> 0.9', require: false
end

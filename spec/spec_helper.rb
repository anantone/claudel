# frozen_string_literal: true

# Charge la source locale de scansion (souvent en avance sur la version publiée sur rubygems) si elle
# est présente (dépôt voisin gems/scansion), sinon le gem installé. SCANSION=publiee force le gem
# installé, celui qu'aura qui installe claudel (rake avant_publication, étape « specs sous la
# scansion publiée »).
SCANSION_LOCALE = File.expand_path('../../scansion/lib', __dir__)
SCANSION_DU_DEPOT = ENV['SCANSION'] != 'publiee' && File.directory?(SCANSION_LOCALE)
$LOAD_PATH.unshift(SCANSION_LOCALE) if SCANSION_DU_DEPOT
$LOAD_PATH.unshift(File.expand_path('../lib', __dir__))

require 'claudel'

# Construit une Scansion::Accents::Analyse factice (sans dépendre d'espeak-ng).
# @param syllables [Array<String>] syllabes IPA (1 token par syllabe)
# @param words [Array<String>] surfaces des mots
# @param groupes [Array<Array(Integer, Integer, Integer)>, nil] plages de tokens
#   [first, last, accent] par groupe ; nil = un seul groupe sur tout le vers
# @param accents_mots [Array<Integer>] indices de syllabes en ˌ
def fake_analysis(syllables, words, groupes: nil, accents_mots: [], regime: nil)
  tokens = words.each_with_index.map do |w, i|
    Scansion::Accents::Token.new(surface: w, nature: :mot, debut: i, fin: i)
  end
  groupes ||= [[0, tokens.size - 1, tokens.last.fin]]
  built = groupes.map do |(first, last, accent)|
    Scansion::Accents::Groupe.new(tokens: tokens[first..last], accent: accent)
  end
  Scansion::Accents::Analyse.new(texte: words.join(' '), syllabes: syllables,
                                 tokens: tokens, groupes: built, temps: built.filter_map(&:accent),
                                 accents_mots: accents_mots, avertissements: [], regime: regime)
end

# Analyse dont les mots couvrent plusieurs syllabes : +mots+ =
# [[surface, debut, fin], ...] (indices de syllabes).
def analysis_words(syllables, mots)
  tokens = mots.map { |w, d, f| Scansion::Accents::Token.new(surface: w, nature: :mot, debut: d, fin: f) }
  group = Scansion::Accents::Groupe.new(tokens: tokens, accent: syllables.size - 1)
  Scansion::Accents::Analyse.new(texte: mots.map(&:first).join(' '), syllabes: syllables, tokens: tokens,
                                 groupes: [group], temps: [group.accent], accents_mots: [], avertissements: [])
end

RSpec.configure do |config|
  config.expect_with(:rspec) { |expectations| expectations.syntax = :expect }
end

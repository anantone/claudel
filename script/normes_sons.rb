#!/usr/bin/env ruby
# frozen_string_literal: true

#
# normes_sons.rb — normes de fréquence des sons pour les grappes sonores du
# critère 1 (lib/claudel/grappes.rb).
#
# Pour chaque corpus, la part des syllabes dont la voyelle (assonance) ou la
# première consonne d'attaque (allitération) est chaque son ; les corpus sont
# moyennés à poids égaux (corpus mixte, à l'image des calibrations de data/).
# Le fichier contient aussi la loi nulle des fenêtres (surprise attendue du
# seul hasard selon leur longueur), pour le t_min par défaut.
#
#   ruby -Ilib script/normes_sons.rb -o data/normes_sons.json \
#     --corpus 'samples/*.txt' --corpus '/tmp/chatiments/*.txt' --corpus '/tmp/racine/*.txt'
#
# Chaque fichier d'un corpus est un poème (lignes vides ignorées, régime
# détecté automatiquement), comme pour `claudel --calibrer`.
#

require 'json'
require 'optparse'
require 'claudel'

out = nil
corpora = []
OptionParser.new do |o|
  o.banner = 'Usage : normes_sons.rb -o SORTIE --corpus GLOB [--corpus GLOB…]'
  o.on('-o', '--output PATH') { |v| out = v }
  o.on('--corpus GLOB') { |v| corpora << Dir[v] }
end.parse!
abort 'normes_sons.rb : -o et au moins un --corpus requis' if out.nil? || corpora.empty?

t_min = Claudel::Criteres::RepetitionGenerale::DEFAUTS[:grappes][:t_min]
poems = corpora.map do |files|
  files.filter_map do |f|
    lines = File.readlines(f, chomp: true).map(&:strip).reject(&:empty?)
    Claudel.analyser(lines) unless lines.empty?
  end
end
normes = Claudel::Grappes::Normes.construire(poems, t_min: t_min)
File.write(out, "#{JSON.pretty_generate(normes)}\n")
puts "== normes des sons : #{poems.map(&:size).join(' + ')} poèmes -> #{out}"
puts "  voyelles : #{normes[:voyelle].first(6).map { |s, p| format('%<s>s %<p>.3f', s: s, p: p) }.join(', ')}"
puts "  consonnes : #{normes[:consonne].first(6).map { |s, p| format('%<s>s %<p>.3f', s: s, p: p) }.join(', ')}"

#!/usr/bin/env ruby
# frozen_string_literal: true

#
# normes_sons.rb — normes de fréquence des sons pour les insistances du
# critère 1 (lib/claudel/insistances.rb).
#
# Pour chaque corpus, la part des syllabes dont la voyelle (assonance) ou la
# première consonne d'attaque (allitération) est chaque son ; les corpus sont
# moyennés à poids égaux (corpus mixte, à l'image des calibrations de data/).
# Le fichier contient aussi la loi nulle des fenêtres (surprise attendue du
# seul hasard selon leur longueur), pour les réglages par défaut (t_min, entrelacs).
#
#   ruby -Ilib script/normes_sons.rb -o data/normes_sons.json \
#     --liste contemporain/selection.txt --liste vers_libre/selection.txt \
#     --liste malherbe/selection_poesie.txt
#
# --corpus GLOB ou --liste FICHIER (un chemin par ligne) : un corpus chacun.
#
# Chaque fichier d'un corpus est un poème (lignes vides ignorées, régime
# détecté automatiquement), comme pour `claudel --calibrer`.
#
# --jobs N : processus de calcul (défaut : un par cœur ; même résultat qu'en
# série). --analyses DOSSIER : cache des analyses de scansion, partagé avec
# `claudel --calibrer --analyses` (voir Claudel::CacheAnalyses). --diction : avec
# les accents de diction de scansion, comme `claudel --diction`.
#

# YJIT (compilateur à la volée de Ruby, ≥ 3.3) : l'analyse va 25 % plus vite.
RubyVM::YJIT.enable if defined?(RubyVM::YJIT.enable)

require 'json'
require 'optparse'
require 'claudel'

out = nil
corpora = []
jobs = Claudel::Parallele.coeurs
cache = nil
diction = false
OptionParser.new do |o|
  o.banner = 'Usage : normes_sons.rb -o SORTIE (--corpus GLOB | --liste FICHIER)…'
  o.on('-o', '--output PATH') { |v| out = v }
  o.on('--corpus GLOB') { |v| corpora << Dir[v] }
  o.on('--liste FICHIER') { |v| corpora << File.readlines(v, chomp: true).reject(&:empty?) }
  o.on('--jobs N', Integer) { |v| jobs = v }
  o.on('--analyses DOSSIER') { |v| cache = Claudel::CacheAnalyses.new(v) }
  o.on('--diction') { diction = true }
end.parse!
abort 'normes_sons.rb : -o et au moins un --corpus ou --liste requis' if out.nil? || corpora.empty?

reglages = Claudel::Insistance::Normes.reglages_de(Claudel::Criteres::Insistances::DEFAUTS[:insistances])
compter = lambda do
  corpora.map do |files|
    Claudel::Parallele.map(files, jobs: jobs) do |f|
      lines = File.readlines(f, chomp: true).map(&:strip).reject(&:empty?)
      next if lines.empty?

      Claudel::Insistance::Normes.comptes(cache ? cache.analyser(lines) : Claudel.analyser(lines))
    end.compact
  end
end
comptes = diction ? Scansion.avec_diction(&compter) : compter.call
normes = Claudel::Insistance::Normes.construire_depuis_comptes(comptes, reglages)
File.write(out, "#{JSON.pretty_generate(normes)}\n")
puts "== normes des sons : #{comptes.map(&:size).join(' + ')} poèmes -> #{out}"
puts "  voyelles : #{normes[:voyelle].first(6).map { |s, p| format('%<s>s %<p>.3f', s: s, p: p) }.join(', ')}"
puts "  consonnes : #{normes[:consonne].first(6).map { |s, p| format('%<s>s %<p>.3f', s: s, p: p) }.join(', ')}"

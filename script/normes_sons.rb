#!/usr/bin/env ruby
# frozen_string_literal: true

#
# normes_sons.rb — normes de fréquence des sons pour le critère :insistances
# (lib/claudel/insistance.rb, data/normes_sons.json).
#
# Pour chaque corpus, la part des syllabes dont la voyelle (assonance) est
# chaque son, ou dont l'attaque contient chaque consonne (allitération) ; les corpus sont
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
# détecté automatiquement), comme pour `claudel --calibrer`. Fichiers et
# listes sont lus en UTF-8 quelle que soit la locale. Un fichier en échec
# (illisible, pas de l'UTF-8…) est signalé et laissé de côté ; les autres
# comptent, et le code de sortie est alors 1.
#
# --jobs N : processus de calcul (défaut : un par cœur ; même résultat qu'en
# série). --analyses DOSSIER : cache des analyses de scansion, partagé avec
# `claudel --calibrer --analyses` (voir Claudel::CacheAnalyses). --diction : avec
# les accents de diction de scansion, comme `claudel --diction`. --tirages N :
# fenêtres tirées par longueur pour la loi nulle (défaut : Normes::TIRAGES ;
# moins pour un essai, 36 s par table sinon).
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
tirages = Claudel::Insistance::Normes::TIRAGES
OptionParser.new do |o|
  o.banner = 'Usage : normes_sons.rb -o SORTIE (--corpus GLOB | --liste FICHIER)…'
  o.on('-o', '--output PATH') { |v| out = v }
  o.on('--corpus GLOB') { |v| corpora << Dir[v] }
  o.on('--liste FICHIER') do |v|
    corpora << File.readlines(v, chomp: true, encoding: Encoding::UTF_8).map(&:strip).reject(&:empty?)
  end
  o.on('--jobs N', Integer) { |v| jobs = v }
  o.on('--analyses DOSSIER') { |v| cache = Claudel::CacheAnalyses.new(v) }
  o.on('--diction') { diction = true }
  o.on('--tirages N', Integer) { |v| tirages = v }
end.parse!
abort 'normes_sons.rb : -o et au moins un --corpus ou --liste requis' if out.nil? || corpora.empty?

reglages = Claudel::Insistance::Normes.reglages_de(Claudel::Criteres::Insistances::DEFAUTS[:insistances])
compter = lambda do
  corpora.map do |files|
    Claudel::Parallele.map(files, jobs: jobs) do |f|
      lines = File.readlines(f, chomp: true, encoding: Encoding::UTF_8).map(&:strip).reject(&:empty?)
      next if lines.empty?

      Claudel::Insistance::Normes.comptes(cache ? cache.analyser(lines) : Claudel.analyser(lines))
    rescue StandardError => e # un fichier en échec n'arrête pas la série
      warn "normes_sons.rb : #{f} : #{e.message}"
      :echec
    end.compact
  end
end
tous = diction ? Scansion.avec_diction(&compter) : compter.call
echecs = tous.sum { |c| c.count(:echec) }
comptes = tous.map { |c| c - [:echec] }
abort 'normes_sons.rb : aucun poème lu' if comptes.all?(&:empty?)

normes = Claudel::Insistance::Normes.construire_depuis_comptes(comptes, reglages, tirages: tirages)
File.write(out, "#{JSON.pretty_generate(normes)}\n")
puts "== normes des sons : #{comptes.map(&:size).join(' + ')} poèmes -> #{out}"
puts "  voyelles : #{normes[:voyelle].first(6).map { |s, p| format('%<s>s %<p>.3f', s: s, p: p) }.join(', ')}"
puts "  consonnes : #{normes[:consonne].first(6).map { |s, p| format('%<s>s %<p>.3f', s: s, p: p) }.join(', ')}"
return unless echecs.positive?

warn "normes_sons.rb : #{echecs} fichiers en échec, laissés de côté"
exit 1

#!/usr/bin/env ruby
# frozen_string_literal: true

#
# split_corpus.rb — prépare un corpus pour `claudel --calibrer`.
#
# La calibration traite chaque fichier comme un poème. Un corpus se présente
# rarement ainsi : recueil d'un seul tenant, pièces de théâtre de 1 500 vers…
# Ce script écrit dans DOSSIER un fichier par unité de calibration :
#
#   (défaut)     un fichier source = une unité (copie, lignes vides retirées)
#   --poemes N    un fichier source = un recueil, dont les poèmes sont séparés
#                par au moins N lignes vides consécutives
#   --blocs N   chaque source est découpée en blocs de N vers ; le dernier
#                bloc, incomplet, est ignoré (N pair : distiques préservés)
#
# Options communes :
#   --sans-titre     ignore la première ligne non vide de chaque source
#   --exclure REGEX  ignore les sources dont le nom correspond
#
# Les sources sont lues en UTF-8. Deux sources de même nom (dans deux
# dossiers) sont refusées : leurs unités porteraient les mêmes noms.
#
# Exemple :
#   ruby script/split_corpus.rb --blocs 20 --sans-titre -o /tmp/racine racine/*.txt
#   claudel --calibrer ma_calibration.json /tmp/racine/*.txt
#

require 'fileutils'
require 'optparse'

module SplitCorpus
  module_function

  USAGE = 'usage: split_corpus.rb [--poemes N | --blocs N] [--sans-titre] [--exclure REGEX] -o DOSSIER SOURCE...'

  def analyser(argv)
    opts = { mode: :fichier }
    analyseur(opts).parse!(argv)
    abort "split_corpus: -o DOSSIER et au moins une source requis\n#{USAGE}" if opts[:out].nil? || argv.empty?
    sources = argv.sort.reject { |f| opts[:exclure]&.match?(File.basename(f)) }
    verifier_noms(sources)
    opts.merge(sources: sources)
  end

  # Les unités portent le nom de leur source sans son dossier : deux sources
  # de même nom (a/phedre.txt, b/phedre.txt) s'écraseraient sans rien dire.
  def verifier_noms(sources)
    doublons = sources.group_by { |f| File.basename(f, '.*') }.select { |_, fs| fs.size > 1 }
    return if doublons.empty?

    abort "split_corpus: sources de même nom, leurs unités s'écraseraient : #{doublons.values.flatten.join(', ')}"
  end

  # N d'au moins 1 (--blocs 0 échouait, --poemes 0 coupait à chaque ligne).
  def nombre_positif(nombre, option)
    return nombre if nombre.positive?

    raise OptionParser::InvalidArgument, "#{option} #{nombre} (un entier positif est attendu)"
  end

  def analyseur(opts)
    OptionParser.new(USAGE) do |p|
      p.on('--poemes N', Integer) { |n| opts.merge!(mode: :poemes, n: nombre_positif(n, '--poemes')) }
      p.on('--blocs N', Integer) { |n| opts.merge!(mode: :blocs, n: nombre_positif(n, '--blocs')) }
      p.on('--sans-titre') { opts[:sans_titre] = true }
      p.on('--exclure REGEX', Regexp) { |r| opts[:exclure] = r }
      p.on('-o', '--sortie DOSSIER') { |d| opts[:out] = d }
    end
  end

  # @return [Array<Array<String>>] unités (listes de vers) d'une source
  def unites(text, opts)
    chunks = morceaux_de_vers(text, opts)
    chunks[0] = chunks[0].drop(1) if opts[:sans_titre] && chunks.any?
    return chunks unless opts[:mode] == :blocs

    chunks.flatten.each_slice(opts[:n]).select { |b| b.size == opts[:n] }
  end

  # Texte coupé en poèmes (--poemes) ou d'un seul tenant ; vers sans lignes vides.
  def morceaux_de_vers(text, opts)
    chunks = opts[:mode] == :poemes ? text.split(/\n(?:[ \t]*\n){#{opts[:n]},}/) : [text]
    chunks.map { |c| c.lines.map(&:strip).reject(&:empty?) }.reject(&:empty?)
  end

  # @return [Integer] nombre d'unités écrites pour +src+
  def ecrire_unites(src, opts)
    list = unites(File.read(src, encoding: Encoding::UTF_8), opts) # quelle que soit la locale
    base = File.basename(src, '.*')
    list.each.with_index(1) do |verses, i|
      File.write(File.join(opts[:out], format('%<base>s-%<i>03d.txt', base: base, i: i)), "#{verses.join("\n")}\n")
    end
    list.size
  end

  def lancer(argv)
    opts = analyser(argv)
    FileUtils.mkdir_p(opts[:out])
    if Dir.glob(File.join(opts[:out], '*.txt')).any?
      warn "split_corpus: #{opts[:out]} contient déjà des unités : elles seront calibrées avec les nouvelles"
    end
    total = opts[:sources].sum { |src| ecrire_unites(src, opts) }
    puts "split_corpus: #{opts[:sources].size} sources -> #{total} unités dans #{opts[:out]}"
  end
end

SplitCorpus.lancer(ARGV) if $PROGRAM_NAME == __FILE__

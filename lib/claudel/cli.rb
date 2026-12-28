# frozen_string_literal: true

require 'optparse'
require_relative '../claudel' unless defined?(Claudel)

#
# cli.rb — ligne de commande de claudel (via bin/claudel).
#
#   claudel --version | --help
#   claudel [--mode auto|classique|contemporain] [--registre soutenu|parle]
#           [--nombres prudente|tous] [--diction] [--repetitions] [--moyenne]
#           [--poids k=w,k=w] [--regler clé=valeur]...
#           [--calibration FICHIER|reference] [--calibrer SORTIE.json]
#           [--jobs N] [--analyses DOSSIER] [--liste FICHIER] <fichier...>
#
# Chaque fichier = un poème (un vers par ligne, lignes vides ignorées) ;
# le rapport affiche le score global de densité phonétique et le détail
# par critère (brut, densité, poids). Un poème hors de portée (Portee) est
# refusé à la lecture du fichier, avant toute scansion.
# --nombres tous lit tous les nombres écrits en chiffres (poème tapé par son
# auteur) ; sans l'option, la lecture prudente de scansion (textes récoltés).
# --diction lit les accents de diction de scansion (Scansion.avec_diction,
# règle 3.6, à l'essai) : le rythme en tient compte, et une calibration faite
# avec (--calibrer) le note dans ses réglages.
# --repetitions ajoute le détail de chaque répétition identifiée
# (position, distance, proximité, pénalité de mot, contribution) ;
# --poids / --regler règlent la pondération (ex. --poids rimes=2.0
# ou --regler poids_positions.groupe=0.3) ; un réglage inconnu ou d'un autre
# genre que celui attendu est une erreur d'usage (Reglages). --moyenne affiche
# la moyenne des scores sur tous les fichiers (comparaison de corpus).
#

module Claudel
  # Ligne de commande de claudel : la mise en œuvre de Claudel.lancer, qui
  # seul fait partie de l'API. Options, lecture des fichiers, rapports.
  # @private
  module CLI
    # Modes de scansion acceptés par --mode.
    MODES = %i[auto classique contemporain].freeze
    # Registres acceptés par --registre (vers contemporain).
    REGISTRES = %i[soutenu parle].freeze
    # Rappel des options (--help, erreur d'usage).
    USAGE = 'usage: claudel [--mode auto|classique|contemporain] [--registre soutenu|parle] ' \
            '[--nombres prudente|tous] [--diction] [--repetitions] [--moyenne] [--poids k=w,k=w] ' \
            '[--regler clé=valeur]... ' \
            '[--calibration cal.json|reference | --calibrer cal.json [--jobs N]] [--analyses DOSSIER] ' \
            '[--liste FICHIER]... <fichier...>'
    # Critères abrégés du tableau « apport par vers ».
    ABREGES = { rimes: 'rim', echos: 'éch', insistances: 'ins', motifs_rythmiques: 'ryt' }.freeze

    class << self
      # Voir Claudel.lancer.
      # @param argv [Array<String>]
      # @return [Integer] code de sortie
      def lancer(argv = ARGV)
        opts = analyser_arguments(argv)
        return erreur_usage(opts[:error]) if opts[:error]
        return sortie_version if opts[:version]
        return sortie_aide if opts[:help]

        return rapport_fichiers(opts) unless opts[:diction]

        Scansion.avec_diction { rapport_fichiers(opts) }
      end

      # @param argv [Array<String>]
      # @return [Hash] :mode, :registre, :nombres, :files, :config, :verbose… ;
      #   ou { error: message } si une option est inconnue, mal formée ou sans
      #   valeur, ou si un réglage est refusé (Reglages.verifier)
      def analyser_arguments(argv)
        opts = { mode: :auto, registre: :soutenu, verbose: false, version: false, help: false, moyenne: false,
                 config: {} }
        opts[:files] = analyseur_options(opts).parse(argv)
        # strip : une espace en fin de ligne rendait le fichier « introuvable »
        opts[:files] += opts.delete(:listes).to_a.flat_map { |l| lire_lignes(l).map(&:strip).reject(&:empty?) }
        Reglages.verifier(opts[:config])
        opts
      rescue OptionParser::ParseError, SystemCallError, ReglageInvalide => e
        { error: e.message }
      end

      private

      # @return [Integer] code de sortie
      def rapport_fichiers(opts)
        return erreur_usage if opts[:files].empty?
        return erreur_usage('--calibrer et --calibration sont exclusifs') if opts[:calibrer] && opts[:calibration]
        return calibrer(opts) if opts[:calibrer]
        return 1 if opts[:calibration] && !appliquer_calibration(opts)

        rapport_tous(opts)
      end

      # @return [Integer] code de sortie (1 si un fichier a échoué)
      def rapport_tous(opts)
        warn 'claudel: --jobs ne sert qu’à --calibrer : les rapports se font en série' if opts[:jobs]
        results = opts[:files].filter_map { |f| rapport_fichier(f, opts) }
        scores = results.filter_map(&:score) # un poème sans son n'a pas de score
        afficher_moyenne(scores) if opts[:moyenne] && scores.any?
        results.size == opts[:files].size ? 0 : 1
      end

      # --calibrer : score le corpus (sans rapport par fichier) et enregistre
      # moyenne / écart-type de la densité de chaque critère. Réparti sur
      # --jobs processus (défaut : un par cœur) ; même résultat qu'en série.
      # Un poème hors de portée (HorsDePortee) est écarté, pas un échec.
      # @return [Integer] code de sortie
      def calibrer(opts)
        tous = scorer_corpus(opts) # sans les poèmes en échec
        results = tous - [:hors_de_portee]
        sortie = opts[:calibrer]
        return rien_a_calibrer(sortie) if results.none? { |r| r.total_phones.positive? }

        Calibration.ajuster(results, config: opts[:config]).tap do |calibration|
          calibration.sauvegarder(sortie)
          afficher_calibration(calibration, sortie)
        end
        tous.size == opts[:files].size ? 0 : 1
      end

      # Aucun poème scoré, ou aucun qui ait des sons : rien à calibrer.
      # @return [Integer] code de sortie
      def rien_a_calibrer(path)
        warn "claudel: aucun poème n'a pu être scoré : #{path} n'est pas écrite"
        1
      end

      def afficher_calibration(calibration, path)
        puts format('== calibration : %<n>d poèmes -> %<path>s', n: calibration.n, path: path)
        afficher_stats(calibration.stats)
        calibration.classes&.each do |classe, c|
          puts format('  vers %<classe>s : %<n>d poèmes', classe: classe, n: c[:n])
          afficher_stats(c[:stats], '  ')
        end
      end

      def afficher_stats(stats, retrait = '')
        stats.each do |key, stat|
          puts format('%<r>s  %<key>-24s moyenne %<moyenne>.5f  écart-type %<ecart_type>.5f', r: retrait, key: key,
                                                                                              **stat)
        end
      end

      # --calibration : charge le fichier dans opts[:config][:calibration].
      # @return [Boolean] succès
      def appliquer_calibration(opts)
        calibration = Calibration.charger(chemin_calibration(opts[:calibration]))
        unless calibration.correspond?(opts[:config])
          warn "claudel: attention, #{opts[:calibration]} a été calculée avec d'autres réglages " \
               "(#{calibration.reglages.inspect})"
        end
        opts[:config] = opts[:config].merge(calibration: calibration)
        true
      rescue ArgumentError, SystemCallError => e
        warn "claudel: #{e.message}"
        false
      end

      # Le mot « reference » désigne la calibration livrée avec le gem
      # (Calibration::CHEMIN_REFERENCE) ; un fichier local de ce nom : ./reference.
      def chemin_calibration(arg)
        arg == 'reference' ? Calibration::CHEMIN_REFERENCE : arg
      end

      # Moyenne des scores sur plusieurs fichiers (comparaison de corpus).
      # @param scores [Array<Float>] au moins un
      def afficher_moyenne(scores)
        puts format('== moyenne : %<n>d fichiers, score %<moyenne>.5f ' \
                    '(médiane %<med>.5f, min %<min>.5f, max %<max>.5f)',
                    n: scores.size, moyenne: scores.sum / scores.size, med: mediane(scores),
                    min: scores.min, max: scores.max)
      end

      # Médiane ; d'un nombre pair de valeurs, la moyenne des deux du milieu.
      def mediane(valeurs)
        tries = valeurs.sort
        milieu = tries.size / 2
        tries.size.odd? ? tries[milieu] : (tries[milieu - 1] + tries[milieu]) / 2.0
      end

      def sortie_version
        puts "claudel #{VERSION}"
        0
      end

      def sortie_aide
        puts USAGE
        0
      end

      def erreur_usage(message = nil)
        warn "claudel: #{message}" if message
        warn USAGE
        1
      end

      # --version et --help sont définis ici : ceux intégrés à OptionParser
      # appelleraient exit, ce que Claudel.lancer (testable) ne doit pas faire.
      def analyseur_options(opts)
        OptionParser.new do |parser|
          definir_options_lecture(parser, opts)
          parser.on('--repetitions') { opts[:verbose] = true }
          parser.on('--moyenne') { opts[:moyenne] = true }
          parser.on('--version') { opts[:version] = true }
          parser.on('-h', '--help') { opts[:help] = true }
          definir_options_reglages(parser, opts)
        end
      end

      # Régime, registre et lecture des nombres de la scansion. Listes de
      # candidats : OptionParser valide --mode et --mode=v ("invalid argument:
      # --mode zzz") sans avaler le fichier suivant.
      # Sans --nombres, opts[:nombres] reste nil : la lecture de scansion
      # (:prudente, celle des textes récoltés) ; « tous » lit aussi appels de
      # note, années et 0, pour un poème tapé par son auteur.
      def definir_options_lecture(parser, opts)
        parser.on('--mode MODE', MODES.map(&:to_s)) { |v| opts[:mode] = v.to_sym }
        parser.on('--registre REGISTRE', REGISTRES.map(&:to_s)) { |v| opts[:registre] = v.to_sym }
        parser.on('--nombres LECTURE', Scansion::LECTURES_NOMBRES.map(&:to_s)) { |v| opts[:nombres] = v.to_sym }
        parser.on('--diction') { opts[:diction] = true }
      end

      def definir_options_reglages(parser, opts)
        parser.on('--poids k=w,...') do |v|
          v.split(',').each { |pair| ajouter_reglage(opts, "poids_criteres.#{pair}") }
        end
        parser.on('--regler clé=valeur') { |v| ajouter_reglage(opts, v) }
        definir_options_calibration(parser, opts)
      end

      def definir_options_calibration(parser, opts)
        parser.on('--calibrer FICHIER') { |v| opts[:calibrer] = v }
        parser.on('--calibration FICHIER') { |v| opts[:calibration] = v }
        parser.on('--jobs N', Integer) { |v| opts[:jobs] = v }
        parser.on('--analyses DOSSIER') { |v| opts[:analyses] = v }
        # un chemin de poème par ligne : un corpus de dizaines de milliers de
        # fichiers ne tient pas sur une ligne de commande
        parser.on('--liste FICHIER') { |v| (opts[:listes] ||= []) << v }
      end

      # « a.b=1.5 » -> fusion profonde dans opts[:config] ({ a: { b: 1.5 } }).
      # @raise [OptionParser::ParseError] si le « =valeur » manque
      def ajouter_reglage(opts, arg)
        key, val = arg.split('=', 2)
        raise OptionParser::ParseError, "attendu clé=valeur, reçu « #{arg} »" if val.nil?

        parsed = key.split('.').map(&:to_sym).reverse.reduce(analyser_valeur(val)) { |acc, k| { k => acc } }
        opts[:config] = Criteres.fusionner_reglages(opts[:config], parsed)
      end

      # « 2 » -> 2, « 0.5 », « .5 », « 1e-3 » -> Float, « true » -> true,
      # « nil » -> nil (désactive un réglage qui le permet, ex. lambda_rime),
      # sinon String.
      def analyser_valeur(val)
        case val
        when /\A-?\d+\z/ then val.to_i
        when /\A-?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?\z/i then val.to_f
        when 'true' then true
        when 'false' then false
        when 'nil' then nil
        else val
        end
      end

      # Rapport d'un fichier ; toute erreur (lecture, scansion…) est signalée
      # sur stderr sans interrompre les fichiers suivants.
      # @return [ResultatScore, false] le résultat, ou false en cas d'échec
      def rapport_fichier(path, opts)
        rapport(path, opts)
      rescue StandardError => e
        warn "claudel: #{path} : #{e.message}"
        false
      end

      # Densités des poèmes du corpus, réparties sur --jobs processus.
      # @return [Array<ResultatScore>]
      def scorer_corpus(opts)
        Parallele.map(opts[:files], jobs: opts.fetch(:jobs, Parallele.coeurs)) do |f|
          densites(score_fichier_protege(f, opts))
        end.compact
      end

      # Comme rapport_fichier, sans affichage (corpus de --calibrer).
      # @return [ResultatScore, :hors_de_portee, false]
      def score_fichier_protege(path, opts)
        Claudel.score(poeme(path, opts), config: opts[:config])
      rescue HorsDePortee => e
        warn "claudel: #{path} : écarté, #{e.message}"
        :hors_de_portee
      rescue StandardError => e
        warn "claudel: #{path} : #{e.message}"
        false
      end

      # Ce que la calibration garde d'un résultat (les densités) : léger à
      # renvoyer d'un processus de calcul à l'autre. nil si le poème a échoué.
      # La longueur médiane des vers et le régime servent à l’ajustement du
      # rythme (Calibration::AJUSTES_LONGUEUR).
      # @return [ResultatScore, nil]
      def densites(result)
        return result if result == :hors_de_portee
        return nil unless result

        # le poids sert aux centiles du score (Calibration#score_par_defaut)
        criteres = result.criteres.transform_values { |d| { densite: d[:densite], poids: d[:poids] } }
        ResultatScore.new(score: result.score, total_phones: result.total_phones, vers: result.vers,
                          criteres: criteres, calibre: result.calibre, longueur_vers: result.longueur_vers,
                          regime: result.regime)
      end

      # Analyses d'un fichier, relues dans le cache --analyses s'il y en a un.
      # @return [Array<Scansion::Accents::Analyse>]
      def poeme(path, opts)
        lines = lire_poeme(path)
        lecture = { mode: opts[:mode], registre: opts[:registre], nombres: opts[:nombres] }
        return Claudel.analyser(lines, **lecture) unless opts[:analyses]

        CacheAnalyses.new(opts[:analyses]).analyser(lines, **lecture)
      end

      # Vers non vides du fichier. Un poème hors de portée (Portee : mots
      # soudés) est refusé ici, avant toute scansion : la vérification ne lit
      # que le texte, et la scansion fait l'essentiel du temps.
      # @return [Array<String>]
      # @raise [HorsDePortee]
      # @raise [ArgumentError] si le fichier n'est pas de l'UTF-8 valide
      def lire_poeme(path)
        lines = lire_lignes(path)
        fautive = lines.index { |l| !l.valid_encoding? }
        raise ArgumentError, "ligne #{fautive + 1} : pas de l'UTF-8 valide (autre encodage ?)" if fautive

        lines.map(&:strip).reject(&:empty?).tap { |vers| Portee.verifier(vers) }
      end

      # Lignes d'un fichier texte, lues en UTF-8 quelle que soit la locale :
      # sous LANG=C (cron, service, conteneur nu), Ruby les lirait en US-ASCII
      # et refuserait le premier accent.
      # @return [Array<String>]
      def lire_lignes(path)
        File.readlines(path, chomp: true, encoding: Encoding::UTF_8)
      end

      # Rapport de densité phonétique d'un fichier de poème : analyses lues
      # dans le cache --analyses s'il y en a un (voir .poeme), détail des
      # répétitions avec --repetitions.
      # @param path [String]
      # @param opts [Hash] options de la ligne de commande
      # @return [ResultatScore]
      # @raise [HorsDePortee] avant toute scansion (voir lire_poeme)
      def rapport(path, opts)
        poem = poeme(path, opts)
        result = Claudel.score(poem, config: opts[:config])
        puts entete(path, result)
        puts ligne_score(result)
        result.criteres.each { |name, detail| puts ligne_critere(name, detail) }
        afficher_repetitions(result, poem) if opts[:verbose]
        result
      end

      def entete(path, result)
        format('== %<path>s (%<vers>d vers, %<phones>d phones)',
               path: path, vers: result.vers, phones: result.total_phones)
      end

      def ligne_score(result)
        return 'score de densité phonétique : aucun (poème sans son)' if result.score.nil?
        return format('score de densité phonétique : %<score>.5f', score: result.score) unless result.calibre

        line = format('score de densité phonétique (calibré, en écarts-types) : %<score>+.3f', score: result.score)
        result.centile ? "#{line}  (#{texte_centile(result.centile)})" : line
      end

      def ligne_critere(name, detail)
        line = format('  %<name>-24s poids %<poids>4.1f  brut %<brut>9.3f  densité %<densite>.5f',
                      name: name, poids: detail[:poids], brut: detail[:brut], densite: detail[:densite])
        line = format('%<line>s  z %<z>+.2f', line: line, z: detail[:centre_reduit]) if detail[:centre_reduit]
        detail[:centile] ? format('%<line>s  centile %<c>3.0f', line: line, c: detail[:centile]) : line
      end

      # « plus dense que 85 % du corpus »
      def texte_centile(centile)
        format('plus dense que %<c>.0f %% du corpus', c: centile)
      end

      # Rapport détaillé des répétitions identifiées (heuristiques, notes §2/§3).
      # Utilise les répétitions déjà calculées par Claudel.score (pas de double calcul).
      def afficher_repetitions(result, poem, top: 40)
        afficher_positionnel(result.criteres[:rimes][:repetitions])
        afficher_general('échos', result.criteres[:echos][:repetitions], top)
        afficher_general('insistances (assonances, allitérations)', result.criteres[:insistances][:repetitions], top)
        afficher_rythme(result.criteres[:motifs_rythmiques][:repetitions], poem)
        afficher_par_vers(result, poem)
      end

      # Motifs du critère rythmique : vers réguliers, signature dominante reprise.
      def afficher_rythme(motifs, poem)
        puts format('-- motifs rythmiques : brut %<t>.3f ; signatures : %<sigs>s --',
                    t: motifs.sum(&:total), sigs: signatures(poem))
        motifs.each { |m| puts bloc_motif(m) }
      end

      def bloc_motif(motif)
        sig = motif.signature.join('+')
        if motif.type == :recurrence
          format('  [signature dominante %<sig>s] reprise %<k>d fois (v%<vers>s), total %<total>.3f',
                 sig: sig, k: motif.valeur, vers: motif.vers.join(', v'), total: motif.total)
        else
          format('  [vers régulier %<sig>s] v%<v>d, régularité %<r>d, total %<total>.3f',
                 sig: sig, v: motif.vers.first, r: motif.valeur, total: motif.total)
        end
      end

      # Apport de chaque vers (ResultatScore#par_vers), avec sa part de chaque critère.
      def afficher_par_vers(result, poem)
        unite = result.calibre ? 'σ' : 'densité'
        puts format('-- apport par vers (%<u>s) --', u: unite)
        result.par_vers.each_with_index do |pv, i|
          parts = pv[:criteres].map { |k, b| format('%<k>s %<b>.2f', k: ABREGES.fetch(k, k), b: b) }.join(' ')
          puts format('  v%<i>-3d %<v>+8.4f  %<parts>s  %<texte>s',
                      i: i, v: pv[:valeur], parts: parts, texte: poem[i].texte)
        end
      end

      def signatures(poem)
        poem.map { |analysis| Scansion::Rythme.signature_mesures(analysis).inspect }.join(' ')
      end

      def afficher_general(titre, reps, top)
        puts format('-- %<titre>s : %<n>d unités, brut %<t>.3f (top %<k>d) --',
                    titre: titre, n: reps.size, t: reps.sum(&:total), k: [top, reps.size].min)
        reps.first(top).each { |rep| puts bloc_general(rep) }
      end

      def bloc_general(rep)
        return bloc_insistance(rep) if rep.insistance

        head = format('  [%<label>s %<forme>s] valeur %<valeur>.0f, %<count>d occ., total %<total>.3f',
                      label: etiquette_unite(rep), forme: rep.forme, valeur: rep.valeur,
                      count: rep.occurrences.size, total: rep.total)
        ([head] + rep.paires.map { |pair| paire_generale(pair) }).join("\n")
      end

      # Insistance : son, nombre d'occurrences sur l'étendue, surprise,
      # poids, part de l'excédent de sa fenêtre, et les mots.
      def bloc_insistance(rep)
        g = rep.insistance
        format('  [insistance %<label>s %<forme>s] ×%<k>d sur %<etendue>d syll. (v%<v>d), surprise %<s>.2f, ' \
               'poids %<w>.2f, total %<total>.3f : %<words>s',
               label: etiquette_unite(rep), forme: rep.forme, k: rep.occurrences.size, etendue: g.etendue, v: g.fenetre,
               s: g.surprise, w: g.poids, total: rep.total,
               words: rep.occurrences.map(&:mot).join(' '))
      end

      # « voyelle »/« consonne » pour un phone, sinon le type d'unité.
      def etiquette_unite(rep)
        return rep.type.to_s unless rep.type == :phone

        Claudel::Phonemes.voyelle?(rep.forme) ? 'voyelle' : 'consonne'
      end

      def paire_generale(pair)
        from = pair[:premiere]
        to = pair[:seconde]
        format('    v%<v1>d@%<s1>d "%<w1>s" -> v%<v2>d@%<s2>d "%<w2>s" : ' \
               'valeur %<val>.0f d=%<d>d prox=%<p>.3f mot×%<f>.1f%<sat>s contrib=%<c>.3f',
               v1: from.vers, s1: from.debut, w1: from.mot, v2: to.vers, s2: to.debut, w2: to.mot, val: pair[:valeur],
               d: pair[:distance], p: pair[:proximite], f: pair[:facteur_mot], c: pair[:contribution],
               sat: marque_saturation(pair))
      end

      # « sat×0.71 » pour une paire saturée (échos), sinon rien.
      def marque_saturation(pair)
        sat = pair[:saturation]
        sat && sat < 1 ? format(' sat×%.2f', sat) : ''
      end

      def afficher_positionnel(reps)
        puts format('-- rimes et rimes internes : %<n>d formes, brut %<t>.3f --',
                    n: reps.size, t: reps.sum(&:total))
        reps.each { |rep| puts bloc_positionnel(rep) }
      end

      def bloc_positionnel(rep)
        head = format('  [%<label>s %<forme>s] valeur %<valeur>d, %<count>d occ., total %<total>.3f',
                      label: etiquette_rime(rep), forme: rep.forme, valeur: rep.valeur,
                      count: rep.occurrences.size, total: rep.total)
        ([head] + rep.paires.map { |pair| paire_positionnelle(pair) }).join("\n")
      end

      def etiquette_rime(rep)
        return 'rime pauvre' if rep.pauvre

        rep.e_dit ? 'écho au e dit' : 'rime'
      end

      def paire_positionnelle(pair)
        from = pair[:premiere]
        to = pair[:seconde]
        format('    v%<v1>d %<k1>s -> v%<v2>d %<k2>s : ' \
               'poids min %<w>.1f, Δv=%<dv>d prox=%<p>.3f mot×%<f>.1f%<e>s, contrib=%<c>.3f',
               v1: from.vers, k1: from.classe, v2: to.vers, k2: to.classe,
               w: pair[:poids], dv: pair[:ecart_vers], p: pair[:proximite], f: pair.fetch(:facteur_mot, 1.0),
               e: pair[:facteur_e] ? format(' e×%.1f', pair[:facteur_e]) : '', c: pair[:contribution])
      end
    end
  end

  class << self
    # Point d'entrée de la ligne de commande (bin/claudel) : lit les options,
    # puis écrit le rapport de chaque fichier ou la calibration demandée. Une
    # erreur sur un fichier (introuvable, illisible, hors de portée…) est
    # signalée sans interrompre les fichiers suivants.
    # @param argv [Array<String>]
    # @return [Integer] code de sortie (1 si usage invalide ou un fichier en échec)
    def lancer(argv = ARGV) = CLI.lancer(argv)
  end
end

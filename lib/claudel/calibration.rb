# frozen_string_literal: true

require 'json'
require_relative 'ajustement_longueur'
require_relative 'classes_metre'

#
# calibration.rb — standardisation des densités sur un corpus (notes §5).
#
# Les densités brutes des critères n'ont ni la même échelle ni la même
# dispersion (corpus contemporain de référence : échos ≈ 0.015, rimes ≈
# 0.037, rythme ≈ 0.091, insistances ≈ 0.097 ; écart-type égal à la moyenne
# pour les insistances, du quart à la moitié environ pour les autres) : à poids
# égaux, les plus grandes l'emporteraient. Une calibration retient, par
# critère, la moyenne et l'écart-type de la densité sur un corpus ; chaque
# densité est alors centrée-réduite avant pondération
#     z = (densité − moyenne) / écart-type
# si bien qu'un poids de 1.0 a le même sens pour tous les critères, et que le
# score se lit en écarts-types : 0 = poème moyen du corpus, > 0 = plus dense.
#
# Pour la LECTURE, une calibration retient aussi les centiles de chaque
# densité (+centiles+ : 101 valeurs, du minimum au maximum du corpus) et ceux
# du score combiné aux poids par défaut (+centiles_score+) : certaines
# densités sont très asymétriques (insistances : écart-type égal à la
# moyenne en vers libre, environ 4 % de poèmes à 0), si bien qu'un z
# ne dit pas la même chose d'un critère à l'autre ; « plus dense que 85 % du
# corpus » si. Les centiles ne servent qu'à l'affichage : le score combine
# toujours des z. Une calibration sans centiles (antérieure à claudel 0.6)
# reste valable.
#
# RYTHME ET LONGUEUR DES VERS. La densité des motifs rythmiques suit la
# longueur des vers : un vers n'est comparé qu'à lui-même (mesures égales en
# son sein), et un vers long a plus de mesures qui peuvent se répondre. Sur
# des échantillons des trois corpus (2026-12-19), poèmes de vers médians de
# moins de 6 syllabes : z de rythme −2,5 (classique), −1,3 (moderne), −1,1
# (contemporain) ; de 15 et plus : +1,3. Pour les critères de
# AJUSTES_LONGUEUR, la calibration retient donc aussi la pente de la densité
# sur le logarithme de la longueur médiane des vers (+ajustement_longueur+ :
# { pente:, log_moyen: }, moindres carrés sur le corpus), et centre-réduit
# la densité AJUSTÉE
#     densité − pente · (ln longueur − log_moyen)
# moyenne, écart-type et centiles compris : le z compare le poème à ce
# qu'on attend d'un poème du corpus à vers de même longueur. Il reste au
# plus 0,6 σ entre classes de longueur sur les échantillons. Les rimes
# suivent aussi la longueur, en sens inverse, mais c'est une densité réelle
# (une rime revient plus souvent) : elles ne sont pas ajustées. Une
# calibration sans +ajustement_longueur+ (d'avant claudel 1.0) se lit
# comme avant.
#
# Sauf en vers classique (corpus dont la majorité des poèmes de régime
# connu est de régime classique ; utilisateur, 2026-12-22) : la longueur du
# vers y est le mètre, et l'alexandrin, roi du vers classique, garde le
# rythme de ses mesures. Le rythme brut y compense aussi les rimes, plus
# denses en vers courts : ajusté seul, il faisait pencher le score d'ensemble
# vers les vers courts (corrélation avec ln longueur −0,04 → −0,36 sur un
# échantillon).
#
# NORMES PAR CLASSE DE MÈTRE (vers classique ; utilisateur, 2026-12-22). Une
# calibration classique garde aussi, dans +classes+, les statistiques de
# deux classes de poèmes, selon la longueur médiane de leurs vers : vers
# courts (odes, chansons : moins de 10 syllabes) et vers longs
# (décasyllabe et alexandrin). Un poème classique se lit face à sa classe,
# sur les quatre critères : une ode face aux odes, des alexandrins face aux
# alexandrins. Sur le corpus classique entier (43 590 poèmes), les vers
# courts ont plus de rimes et d'insistances, les vers longs plus de rythme ;
# la corrélation du score avec ln longueur passe de −0,17 à −0,07, la part
# des vers courts dans les 10 % du haut de 14 % à 7 % (7-8 syllabes), celle
# des alexandrins de 7 % à 10 %. Les +stats+ restent celles du corpus
# entier (affichage, poème sans longueur). Il faut 30 poèmes au moins dans
# chaque classe ; sinon pas de +classes+ (ClassesMetre).
#
# Les densités dépendent des réglages des critères (proximite_lambda, etc.) :
# la calibration enregistre ceux utilisés (+reglages+) pour pouvoir signaler
# une calibration appliquée avec d'autres réglages.
#

module Claudel
  # Statistiques de calibration (voir en-tête).
  # - +stats+    : { critère => { moyenne:, ecart_type:, centiles:, ajustement_longueur: } }
  #                (+centiles+ absent des calibrations d'avant claudel 0.6 ;
  #                +ajustement_longueur+ : critères de AJUSTES_LONGUEUR, voir l'en-tête)
  # - +n+        : nombre de poèmes du corpus
  # - +reglages+ : réglages des critères au moment de la calibration
  # - +centiles_score+ : centiles du score calibré des poèmes du corpus, chacun
  #                aux poids par défaut de son régime (nil si absents)
  # - +classes+  : { courts: { n:, stats: }, longs: { n:, stats: } } en vers
  #                classique (voir l'en-tête), nil sinon
  Calibration = Struct.new(:stats, :n, :reglages, :centiles_score, :classes, keyword_init: true) do
    # Une calibration d'avant 0.9.2 nomme encore patterns_rythmiques le
    # critère motifs_rythmiques (Criteres::ANCIENNES_CLES).
    def initialize(**)
      super
      self.stats = Criteres.renommer_cles(stats) if stats.is_a?(Hash)
      self.classes = classes&.transform_values { |c| c.merge(stats: Criteres.renommer_cles(c[:stats])) }
    end
  end

  class Calibration
    # Clés de config qui ne changent pas les densités (exclues de +reglages+).
    # poids_diction ne change rien sans accents de diction (scansion, règle
    # 3.6, à l'essai) : il n'entre dans +reglages+ qu'avec eux (reglages_de).
    CLES_NEUTRES = %i[poids_criteres calibration poids_diction].freeze

    # Critères rapportés à la longueur médiane des vers (voir l'en-tête et
    # AjustementLongueur).
    AJUSTES_LONGUEUR = %i[motifs_rythmiques].freeze

    # Calibration de référence livrée avec le gem : vers libre d'auteurs nés
    # depuis 1920 (diverses revues en ligne de 2012 à 2026, recueils). Les z se lisent par
    # rapport à cette norme (un poème rimé classique ressort positif) — corpus
    # et chiffres dans data/README.md.
    CHEMIN_REFERENCE = File.expand_path('../../data/calibration.json', __dir__)

    class << self
      # @return [Calibration] la calibration de référence (CHEMIN_REFERENCE)
      def reference = charger(CHEMIN_REFERENCE)

      # Calibre sur un corpus déjà scoré (scores non calibrés). Les poèmes
      # sans phones (fichier vide…) sont ignorés : leurs densités nulles
      # fausseraient moyenne et écart-type.
      # @param results [Array<ResultatScore>]
      # @param config [Hash] réglages utilisés pour scorer +results+
      # @return [Calibration]
      # @raise [ArgumentError] si aucun poème non vide
      # @raise [ReglageInvalide] réglage inconnu ou d'un autre genre (voir Reglages)
      def ajuster(results, config: {})
        Reglages.verifier(config)
        results = results.select { |r| r.total_phones.positive? }
        raise ArgumentError, 'calibration : corpus vide' if results.empty?

        cal = construire(results, config)
        # avec --poids, les scores du corpus ne sont pas aux poids par défaut
        cal.centiles_score = centiles(results.map { |r| cal.score_par_defaut(r) }) unless config[:poids_criteres]
        cal
      end

      # Calibration sans centiles du score : vers classique sans ajustement du
      # rythme, avec normes par classe (voir l'en-tête).
      def construire(results, config)
        classique = classique?(results)
        new(stats: stats_densite(results, ajuster: !classique), n: results.size, reglages: reglages_de(config),
            classes: classique ? stats_par_classe(results) : nil)
      end

      # @return [Hash{Symbol => Hash}] { critère => { moyenne:, ecart_type:, centiles: } }, plus
      #   +ajustement_longueur+ pour les critères de AJUSTES_LONGUEUR (voir l'en-tête)
      #   (sauf avec +ajuster+ faux : vers classique, voir l'en-tête)
      def stats_densite(results, ajuster: true)
        longueurs = ajuster ? results.map(&:longueur_vers) : Array.new(results.size)
        results.first.criteres.keys.to_h do |key|
          [key, stats_critere(key, results.map { |r| r.criteres[key][:densite] }, longueurs)]
        end
      end

      # Statistiques d'un critère, sur ses densités ajustées à la longueur des
      # vers s'il est de AJUSTES_LONGUEUR et que le corpus s'y prête.
      def stats_critere(key, values, longueurs)
        ajustement = AJUSTES_LONGUEUR.include?(key) && AjustementLongueur.ajuster(longueurs, values)
        return stats_valeurs(values) unless ajustement

        ajustement = ajustement.transform_values { |v| arrondi(v) }
        ajustees = longueurs.zip(values).map { |lg, v| AjustementLongueur.densite(v, ajustement, lg) }
        stats_valeurs(ajustees).merge(ajustement_longueur: ajustement)
      end

      # Statistiques des classes de mètre (voir l'en-tête) ; nil si une classe a
      # trop peu de poèmes.
      def stats_par_classe(results)
        ClassesMetre.grouper(results)&.transform_values do |poemes|
          { n: poemes.size, stats: stats_densite(poemes, ajuster: false) }
        end
      end

      # Corpus de vers classique : plus de la moitié de ses poèmes de régime
      # connu sont de régime classique (voir l'en-tête).
      def classique?(results) = results.filter_map(&:regime).then { |r| r.count(:classique) * 2 > r.size }

      def stats_valeurs(values)
        { moyenne: moyenne(values), ecart_type: ecart_type(values), centiles: centiles(values) }
      end

      # Centiles 0 à 100 de +values+ (interpolation linéaire entre les rangs),
      # arrondis à 6 chiffres significatifs.
      # @return [Array<Float>] 101 valeurs croissantes
      def centiles(values)
        sorted = values.sort
        (0..100).map { |p| arrondi(quantile(sorted, p / 100.0)) }
      end

      # Quantile +part+ (0 à 1) d'une liste triée, interpolé entre les rangs.
      def quantile(sorted, part)
        h = (sorted.size - 1) * part
        lo = h.floor
        return sorted[lo] if lo >= sorted.size - 1

        sorted[lo] + ((h - lo) * (sorted[lo + 1] - sorted[lo]))
      end

      # 6 chiffres significatifs (fichiers lisibles).
      def arrondi(value) = value.zero? ? 0.0 : value.round(5 - Math.log10(value.abs).floor)

      # Rang centile de +value+ parmi des centiles (voir .centiles) : part du
      # corpus, en %, sous +value+ ; une valeur partagée par plusieurs centiles
      # (beaucoup de poèmes à 0) prend le milieu de leur plage.
      # @return [Float] entre 0 et 100
      # @private
      def rang_centile(cents, value)
        return 0.0 if value < cents.first
        return 100.0 if value > cents.last

        bas = cents.index { |v| v >= value }
        haut = cents.rindex { |v| v <= value }
        return (bas + haut) / 2.0 if bas <= haut

        haut + ((value - cents[haut]) / (cents[bas] - cents[haut]))
      end

      # @param path [String] fichier JSON écrit par #sauvegarder
      # @return [Calibration]
      # @raise [ArgumentError] fichier qui n'est pas une calibration : JSON mal
      #   formé, clé manquante, statistique d'un autre genre (voir FormeCalibration)
      def charger(path)
        data = JSON.parse(File.read(path, encoding: Encoding::UTF_8), symbolize_names: true)
        raise ArgumentError, 'un objet JSON { "stats", "n", … } est attendu' unless data.is_a?(Hash)

        FormeCalibration.verifier(data)
        new(stats: data.fetch(:stats), n: data.fetch(:n), reglages: data.fetch(:reglages, {}),
            centiles_score: data[:centiles_score], classes: data[:classes])
      rescue KeyError, JSON::ParserError, ArgumentError => e
        raise ArgumentError, "calibration invalide (#{path}) : #{e.message}"
      end

      # Réglages EFFECTIFS des critères (DEFAUTS de chaque critère + +config+),
      # ceux qui influent sur les densités : un défaut modifié dans le code
      # (ex. lambda_rime) rend donc une ancienne calibration incompatible.
      # Sous forme JSON (symboles -> chaînes) : comparables avant et après
      # #sauvegarder/.charger.
      # Dans un bloc Scansion.avec_diction, les densités lisent les accents de
      # diction : +reglages+ porte alors « diction: true » et poids_diction, si
      # bien qu'une calibration faite avec eux ne correspond pas à un score fait
      # sans eux, ni l'inverse. Sans eux, rien ne change (calibrations d'avant).
      # @return [Hash]
      # @private
      def reglages_de(config)
        diction = Scansion.diction?
        neutres = diction ? CLES_NEUTRES - %i[poids_diction] : CLES_NEUTRES
        effective = Criteres.fusionner_reglages(Reglages.par_defaut, config).except(*neutres)
        effective[:diction] = true if diction
        JSON.parse(JSON.generate(effective), symbolize_names: true)
      end

      def moyenne(values) = values.sum / values.size.to_f

      # Écart-type de population (le corpus est la référence, pas un échantillon).
      def ecart_type(values)
        avg = moyenne(values)
        Math.sqrt(values.sum { |v| (v - avg)**2 } / values.size)
      end
    end

    # Densité centrée-réduite ; 0.0 si le critère est constant sur le corpus.
    # Ajustée à la longueur des vers si la calibration le fait pour ce critère.
    # @param key [Symbol] critère
    # @param density [Float]
    # @param longueur [Float, nil] longueur médiane des vers du poème
    #   (ResultatScore#longueur_vers) ; nil : densité non ajustée
    # @return [Float]
    # @raise [ArgumentError] si le critère est absent de la calibration
    def centrer_reduire(key, density, longueur = nil)
      stat = stats_pour(longueur)[key] or raise ArgumentError, "calibration : critère #{key} absent"
      return 0.0 unless stat[:ecart_type].positive?

      (AjustementLongueur.densite(density, stat[:ajustement_longueur], longueur) - stat[:moyenne]) / stat[:ecart_type]
    end

    # Écart-type de la densité d'un critère sur le corpus, ou sur la classe de
    # mètre de +longueur+ (0.0 si absent).
    def ecart_type(key, longueur = nil) = stats_pour(longueur).dig(key, :ecart_type).to_f

    # Statistiques qui servent à un poème de longueur médiane +longueur+ : celles
    # de sa classe de mètre s'il y en a (vers classique), sinon celles du corpus.
    # @return [Hash{Symbol => Hash}]
    def stats_pour(longueur)
      classes&.dig(ClassesMetre.classe(longueur), :stats) || stats
    end

    # Rang centile d'une densité dans le corpus (0 à 100) ; nil sans centiles.
    # Densité ajustée à la longueur des vers comme dans #centrer_reduire.
    # @return [Float, nil]
    def centile(key, density, longueur = nil)
      stat = stats_pour(longueur)[key]
      return nil unless stat&.dig(:centiles)

      Calibration.rang_centile(stat[:centiles],
                               AjustementLongueur.densite(density, stat[:ajustement_longueur], longueur))
    end

    # Rang centile d'un score calibré aux poids par défaut ; nil sans centiles.
    # @return [Float, nil]
    def centile_score(score)
      centiles_score && Calibration.rang_centile(centiles_score, score)
    end

    # Score calibré d'un résultat NON calibré, aux poids par défaut de son
    # régime (ceux de +result+ quand le corpus a été scoré sans --poids).
    # @param result [ResultatScore]
    # @return [Float]
    def score_par_defaut(result)
      total = result.criteres.values.sum { |d| d[:poids] }
      return 0.0 unless total.positive?

      result.criteres.sum { |key, d| d[:poids] * centrer_reduire(key, d[:densite], result.longueur_vers) } / total
    end

    # @return [Boolean] +config+ a les mêmes réglages de critères que la calibration
    def correspond?(config)
      Calibration.reglages_de(config) == reglages
    end

    # @param path [String]
    def sauvegarder(path)
      File.write(path, "#{JSON.pretty_generate(to_h.compact)}\n")
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :stats_densite, :stats_critere, :stats_valeurs, :centiles, :quantile, :arrondi, :moyenne,
                         :ecart_type, :classique?, :stats_par_classe, :construire
  end
end

# frozen_string_literal: true

require_relative '../criteres'

module Claudel
  module Criteres
    # Critère 3 — motifs rythmiques (notes §4) : la répétition a une valeur
    # en soi. Par vers : Rythme.signature_mesures + Rythme.score (régularité
    # interne) ; une mesure va d'un accent au suivant, le e posttonique
    # ouvrant la suivante (scansion, règle 3.5 e).
    # Par poème : récurrence des signatures entre vers (la signature dominante
    # répétée rapporte +1 par vers au-delà du premier).
    # Vers courts : chaque apport est multiplié par min(1, syllabes du vers /
    # pas_min). Des vers d'un mot (« la / mer // je verse ») ou de deux
    # syllabes reprenaient tous la même signature [1] ou [2] et faisaient un
    # rythme record (z +9) ; c'est la coupe qui revenait, pas une cadence.
    # Comme pour les insistances, le score suit la longueur du texte plutôt
    # que sa coupe en vers.
    # Accents de diction (scansion, règle 3.6, à l'essai) : le critère est
    # compté deux fois, sur les mesures des groupes (poids 1 − poids_diction)
    # et sur les mesures fines, où les ˌ coupent aussi (poids_diction) ; un
    # ˌ vaut ainsi une fraction d'accent de groupe. Sauf pour un écho : une
    # répétition qu'un ˌ crée avec la mesure d'un autre groupe compte en
    # entier (Scansion::Rythme.echos_diction). Sans ˌ, rien ne change.
    module MotifsRythmiques
      NOM = :motifs_rythmiques

      # Points de départ — surchargeables via config.
      DEFAUTS = {
        bonus_vers: 1.0, # poids du score de régularité de chaque vers
        bonus_recurrence: 1.0, # poids de chaque répétition de la signature dominante
        pas_min: 6, # syllabes sous lesquelles un vers ne compte qu'en partie (nil ou 0 : en entier)
        poids_diction: 0.3 # part des mesures fines (accents de diction ˌ comptés), provisoire
      }.freeze
      # Réglages numériques que nil désactive (voir Claudel::Reglages).
      DESACTIVABLES = %i[pas_min].freeze

      # Un motif rythmique qui rapporte au score (voir .expliquer) :
      # - +type+      : :vers (régularité interne d'un vers) ou :recurrence
      #                 (signature dominante reprise de vers en vers) ;
      # - +signature+ : tailles des mesures (Rythme.signature_mesures) ;
      # - +vers+      : indices des vers qui la portent (un seul pour :vers) ;
      # - +valeur+    : Rythme.score de la signature (:vers), nombre de reprises
      #                 au-delà du premier vers (:recurrence) ;
      # - +total+     : apport au score brut (valeur × bonus × part, la part
      #                 d'un vers court étant syllabes / pas_min) ;
      # - +diction+   : vrai pour un motif des seules mesures fines (accents
      #                 de diction comptés), nil sinon.
      Motif = Struct.new(:type, :signature, :vers, :valeur, :total, :diction, keyword_init: true)

      class << self
        def cle = NOM

        def poids_par_defaut(_regime = nil) = 1.0

        # @param poem [Array<Scansion::Accents::Analyse>]
        # @param config [Hash] surcharges de DEFAUTS
        # @return [Float] score brut
        def score_brut(poem, config = {})
          expliquer(poem, config).sum(&:total)
        end

        # Motifs qui font le score brut : un par vers régulier (score de
        # régularité > 0), plus la récurrence de la signature dominante si elle
        # revient. Leurs totaux font le score brut.
        # @return [Array<Motif>] du plus fort au plus faible
        def expliquer(poem, config = {})
          cfg = Criteres.fusionner_reglages(DEFAUTS, config)
          motifs_des_lectures(poem, cfg).sort_by { |m| [-m.total, m.vers.first] }
        end

        # Somme des scores de régularité (Rythme.score) de chaque vers.
        def scores_vers(signatures)
          signatures.sum { |sig| Scansion::Rythme.score(sig) }
        end

        # Nombre de vers au-delà du premier partageant la signature dominante.
        def recurrence(signatures)
          [signatures.tally.values.max.to_i - 1, 0].max
        end

        private

        # Motifs des mesures des groupes, et, si des accents de diction les
        # coupent autrement, des mesures fines (voir l'en-tête).
        def motifs_des_lectures(poem, cfg)
          signatures = poem.map { |analysis| Scansion::Rythme.signature_mesures(analysis) }
          fines = poem.map { |analysis| signature_fine(analysis) }
          w = cfg[:poids_diction].to_f
          return motifs_de(signatures, cfg, 1.0) if fines == signatures || w.zero?

          motifs = fusionner(motifs_de(signatures, cfg, 1.0 - w), motifs_de(fines, cfg, w))
          ajouter_echos(motifs, poem, fines, cfg, 1.0 - w)
        end

        # Échos de diction (Scansion::Rythme.echos_diction) : la répétition
        # qu'un ˌ crée avec la mesure d'un autre groupe compte en entier ; la
        # part qui manque aux mesures fines (1 − poids_diction) s'ajoute à leur
        # motif de vers.
        def ajouter_echos(motifs, poem, fines, cfg, facteur)
          poem.each_with_index do |analysis, i|
            echo = echo_de(analysis)
            next unless echo.positive?

            motif = motifs.find { |m| m.type == :vers && m.vers == [i] && m.signature == fines[i] }
            crediter(motif, facteur * echo, cfg) if motif
          end
          motifs
        end

        def crediter(motif, points, cfg)
          motif.total += cfg[:bonus_vers] * points * part(motif.signature, cfg[:pas_min])
        end

        def echo_de(analysis)
          return 0 unless analysis.respond_to?(:diction) && Scansion::Rythme.respond_to?(:echos_diction)

          Scansion::Rythme.echos_diction(analysis)
        end

        # Mesures fines d'un vers : ses accents de diction coupent aussi (une
        # scansion sans eux donne les mesures des groupes).
        def signature_fine(analysis)
          diction = analysis.respond_to?(:diction) && analysis.diction.to_a.any?
          diction ? Scansion::Rythme.signature_mesures(analysis, diction: true) : Scansion::Rythme.signature_mesures(analysis)
        end

        # Motifs d'une lecture (signatures des vers), totaux multipliés par +facteur+.
        def motifs_de(signatures, cfg, facteur)
          motifs = motifs_vers(signatures, cfg[:bonus_vers] * facteur, cfg[:pas_min])
          rec = motif_recurrence(signatures, cfg[:bonus_recurrence] * facteur, cfg[:pas_min])
          rec ? motifs << rec : motifs
        end

        # Motifs des deux lectures : un motif présent dans les deux (même type,
        # signature et vers) reprend son total entier ; les autres gardent leur
        # part, ceux des seules mesures fines marqués +diction+.
        def fusionner(groupes, fins)
          communs = groupes.to_h { |m| [cle_motif(m), m] }
          seuls = fins.reject { |m| communs[cle_motif(m)]&.tap { |c| c.total += m.total } }
          communs.values + seuls.each { |m| m.diction = true }
        end

        def cle_motif(motif) = [motif.type, motif.signature, motif.vers]

        # Part d'un vers de signature +sig+ : min(1, syllabes / pas_min).
        def part(sig, pas_min)
          pas_min.to_f.positive? ? [sig.sum / pas_min.to_f, 1.0].min : 1.0
        end

        def motifs_vers(signatures, bonus, pas_min)
          signatures.each_with_index.filter_map do |sig, i|
            score = Scansion::Rythme.score(sig)
            next unless score.positive?

            Motif.new(type: :vers, signature: sig, vers: [i], valeur: score, total: bonus * score * part(sig, pas_min))
          end
        end

        # La signature dominante (à égalité, la première du poème) et ses vers.
        def motif_recurrence(signatures, bonus, pas_min)
          return nil if signatures.empty?

          sig, count = signatures.tally.max_by { |_, c| c }
          return nil if count < 2

          vers = signatures.each_index.select { |i| signatures[i] == sig }
          Motif.new(type: :recurrence, signature: sig, vers: vers, valeur: count - 1,
                    total: bonus * (count - 1) * part(sig, pas_min))
        end
      end
    end

    enregistrer(MotifsRythmiques)

    # Ancien nom du module (« patterns rythmiques », jusqu'à 0.9.1).
    PatternsRythmiques = MotifsRythmiques
  end
end

# frozen_string_literal: true

#
# claudel.rb — point d'entrée du gem claudel : quantification de certaines
# caractéristiques mesurables du gem scansion, pour modéliser numériquement
# des notions comme la « densité phonétique » d'un poème.
#
# Organisation sous lib/claudel/ :
#   version.rb    Claudel::VERSION
#   phonemes.rb   Claudel::Phonemes — découpage des syllabes IPA en phones
#   unites.rb     Claudel::Unites — unités de répétition (phone, syllabe,
#                 syllabe inversée) extraites d'un poème ; inversions.rb,
#                 les seules inversées ; racines.rb, chaines.rb : mots de
#                 même racine, saturation d'une chaîne d'échos ;
#                 niveaux_mots.rb, mot_ou_nom.rb : ce que vaut un mot
#                 grammatical, et « pas », « or », « tout »… nom ou non
#   insistance.rb Claudel::Insistance — insistances (assonance, allitération)
#                 du critère :insistances, et leurs normes de fréquence
#                 (data/normes_sons.json)
#   positions.rb  Claudel::Positions — positions remarquables d'un vers
#   criteres.rb   Claudel::Criteres — registre des critères (notes §5)
#   reglages.rb   Claudel::Reglages — réglages connus, vérifiés (ReglageInvalide)
#   rime.rb       Claudel::Rime — forme d'une rime ou d'un écho (voyelle et ce qui suit)
#   criteres/*.rb les critères : Rimes, Echos, Insistances, MotifsRythmiques
#   calibration.rb Claudel::Calibration — standardisation des densités sur un corpus ;
#                 forme_calibration.rb, la forme d'un fichier de calibration ;
#                 ajustement_longueur.rb, le rythme rapporté à la longueur des
#                 vers ; classes_metre.rb, les normes par classe de mètre
#   portee.rb     Claudel::Portee — poèmes hors de portée, refusés (HorsDePortee)
#   score.rb      Claudel.score — score global de densité phonétique par poème ;
#                 par_vers.rb, l'apport de chaque vers
#   parallele.rb, cache_analyses.rb   calcul d'un corpus sur plusieurs processus,
#                 analyses gardées sur disque le temps d'une série de calculs
#   cli.rb        Claudel.lancer — ligne de commande (via bin/claudel)
#
# `require "claudel"` charge scansion + tout ceci sans effet de bord.
# Les renvois « notes §n » du code visent des notes de conception qui ne
# font pas partie du gem.
#

require 'scansion'

require_relative 'claudel/version'
require_relative 'claudel/phonemes'
require_relative 'claudel/unites'
require_relative 'claudel/racines'
require_relative 'claudel/chaines'
require_relative 'claudel/niveaux_mots'
require_relative 'claudel/positions'
require_relative 'claudel/criteres'
require_relative 'claudel/reglages'
require_relative 'claudel/criteres/rimes'
require_relative 'claudel/criteres/echos'
require_relative 'claudel/criteres/insistances'
require_relative 'claudel/criteres/motifs_rythmiques'
require_relative 'claudel/forme_calibration'
require_relative 'claudel/calibration'
require_relative 'claudel/parallele'
require_relative 'claudel/cache_analyses'
require_relative 'claudel/portee'
require_relative 'claudel/score'
require_relative 'claudel/cli'

# Quantification des caractéristiques scansion.
module Claudel
  class << self
    # Analyse un poème (liste de vers) via scansion. La portée (Portee) n'est
    # pas vérifiée ici : pour refuser un poème avant de le scander, appeler
    # Portee.verifier(lines) d'abord, comme le font Claudel.score et le CLI.
    # @param lines [Array<String>] les vers
    # @param mode [Symbol] :auto (défaut), :classique ou :contemporain
    # @param registre [Symbol] :soutenu (défaut) ou :parle (vers contemporain :
    #   e caducs qui tombent davantage, voir scansion)
    # @param transcriptions [Hash{Integer => String}] lectures imposées par vers
    #   (voir Scansion::Accents.analyser_lignes)
    # @param nombres [Symbol, nil] lecture des nombres écrits en chiffres
    #   (Scansion.avec_nombres) : :prudente (textes récoltés : appel de note,
    #   année et 0 restent muets) ou :tous (poème tapé par son auteur) ; nil
    #   (défaut) garde la lecture en cours, :prudente hors d'un
    #   Scansion.avec_nombres
    # @return [Array<Scansion::Accents::Analyse>]
    def analyser(lines, mode: :auto, registre: :soutenu, transcriptions: {}, nombres: nil)
      Scansion::Accents.analyser_lignes(lines, mode: mode, registre: registre, transcriptions: transcriptions,
                                               nombres: nombres)
    end
  end
end

# frozen_string_literal: true

require 'digest'
require 'fileutils'

module Claudel
  # Analyses de scansion gardées sur disque, le temps d'une suite de calculs
  # sur les mêmes corpus (normes des sons, puis calibrations, puis relevé) :
  # la scansion fait 70 à 90 % du temps, la relire coûte 2 à 7 ms par poème.
  #
  # La clé est le contenu (vers, mode, registre, version de scansion), pas le
  # nom du fichier. Elle ne voit pas les changements non publiés du code de
  # scansion : un dossier de cache ne sert donc qu'à une seule série de
  # calculs (lab/regenerer_calibrations.rb en crée un neuf à chaque lancement).
  class CacheAnalyses
    attr_reader :dossier

    # @param dossier [String] créé s'il n'existe pas
    def initialize(dossier)
      @dossier = dossier
      FileUtils.mkdir_p(dossier)
    end

    # Comme Claudel.analyser, en relisant l'analyse si elle est déjà faite.
    # Plusieurs processus peuvent écrire en même temps (écriture puis rename).
    # @return [Array<Scansion::Accents::Analyse>]
    def analyser(lines, mode: :auto, registre: :soutenu)
      chemin = File.join(@dossier, "#{cle(lines, mode, registre)}.marshal")
      if File.exist?(chemin)
        return Marshal.load(File.binread(chemin)) # rubocop:disable Security/MarshalLoad -- notre propre cache
      end

      Claudel.analyser(lines, mode: mode, registre: registre).tap do |analyses|
        provisoire = "#{chemin}.#{Process.pid}.tmp"
        File.binwrite(provisoire, Marshal.dump(analyses))
        File.rename(provisoire, chemin)
      end
    end

    private

    def cle(lines, mode, registre)
      Digest::SHA256.hexdigest(Marshal.dump([Scansion::VERSION, mode.to_s, registre.to_s, lines]))
    end
  end
end

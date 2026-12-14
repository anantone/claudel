# frozen_string_literal: true

require 'digest'
require 'fileutils'

module Claudel
  # Analyses de scansion gardées sur disque, le temps d'une suite de calculs
  # sur les mêmes corpus (normes des sons, puis calibrations, puis relevé) :
  # la scansion fait 70 à 90 % du temps, la relire coûte 2 à 7 ms par poème.
  #
  # La clé est le contenu (vers, mode, registre, lecture des nombres, diction, version
  # de scansion), pas le nom du fichier. Elle ne voit pas les changements non
  # publiés du code de scansion : un dossier de cache ne sert donc qu'à une
  # seule série de calculs (lab/calibration/regenerer_calibrations.rb en crée
  # un neuf à chaque lancement).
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
    def analyser(lines, mode: :auto, registre: :soutenu, nombres: nil)
      chemin = File.join(@dossier, "#{cle(lines, mode, registre, nombres)}.marshal")
      if File.exist?(chemin)
        return Marshal.load(File.binread(chemin)) # rubocop:disable Security/MarshalLoad -- notre propre cache
      end

      Claudel.analyser(lines, mode: mode, registre: registre, nombres: nombres).tap do |analyses|
        provisoire = "#{chemin}.#{Process.pid}.tmp"
        File.binwrite(provisoire, Marshal.dump(analyses))
        File.rename(provisoire, chemin)
      end
    end

    private

    # La lecture des nombres (celle demandée, sinon celle en cours) n'entre
    # dans la clé que si elle n'est pas la lecture prudente, celle par défaut :
    # la clé d'une analyse faite ainsi reste celle d'avant l'option.
    def cle(lines, mode, registre, nombres)
      parts = [Scansion::VERSION, mode.to_s, registre.to_s, lines]
      lecture = nombres || Scansion::Nombres.lecture
      parts << lecture.to_s unless lecture == :prudente
      # de même les accents de diction (Scansion.avec_diction), absents par défaut
      parts << 'diction' if Scansion.respond_to?(:diction?) && Scansion.diction?
      Digest::SHA256.hexdigest(Marshal.dump(parts))
    end
  end
end

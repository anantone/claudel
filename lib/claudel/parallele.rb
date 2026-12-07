# frozen_string_literal: true

require 'etc'

module Claudel
  # Calcul réparti sur plusieurs processus (fork), pour les corpus : la
  # scansion d'un poème prend 0.1 à 0.3 s, et un corpus en compte des milliers.
  # Les résultats reviennent dans l'ordre des éléments : moyennes, sommes et
  # fichiers produits sont les mêmes qu'en série.
  module Parallele
    module_function

    # Nombre de processus par défaut : un par cœur.
    def coeurs = Etc.nprocessors

    # Comme +items.map(&bloc)+, réparti sur +jobs+ processus. Les éléments sont
    # distribués en alternance (i, i + jobs, …) pour équilibrer les longueurs
    # de poèmes ; chaque résultat revient au parent par Marshal. En série si
    # +jobs+ <= 1, s'il y a moins de deux éléments, ou si fork n'existe pas.
    # Le bloc doit gérer ses propres erreurs : une exception dans un processus
    # fils fait échouer l'ensemble.
    # @param items [Array]
    # @param jobs [Integer]
    # @return [Array] les résultats du bloc, dans l'ordre de +items+
    def map(items, jobs: coeurs, &bloc)
      jobs = [jobs.to_i, items.size].min
      return items.map(&bloc) if jobs <= 1 || !Process.respond_to?(:fork)

      rassembler(Array.new(jobs) { |k| lancer(items, k, jobs, &bloc) }, items.size)
    end

    # Résultats des fils, remis dans l'ordre des éléments.
    def rassembler(fils, taille)
      resultats = Array.new(taille)
      fils.each_with_index do |(pid, lecture), k|
        recevoir(pid, lecture).each_with_index { |v, j| resultats[k + (j * fils.size)] = v }
      end
      resultats
    end

    # Processus fils pour les éléments k, k + jobs, … ; renvoie [pid, lecture].
    # @private
    def lancer(items, indice, jobs, &bloc)
      lecture, ecriture = IO.pipe
      pid = fork do
        lecture.close
        Marshal.dump((indice...items.size).step(jobs).map { |i| bloc.call(items[i]) }, ecriture)
        ecriture.close
        exit!(0) # sans les at_exit du parent (rspec, minitest…)
      end
      ecriture.close
      [pid, lecture]
    end

    def recevoir(pid, lecture)
      donnees = lecture.read
      lecture.close
      _, statut = Process.wait2(pid)
      raise "claudel : un processus de calcul a échoué (#{statut})" unless statut.success? && !donnees.empty?

      Marshal.load(donnees) # rubocop:disable Security/MarshalLoad -- données de nos propres processus
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :rassembler, :recevoir
  end
end

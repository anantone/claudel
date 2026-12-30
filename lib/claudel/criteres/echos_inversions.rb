# frozen_string_literal: true

module Claudel
  module Criteres
    # Syllabes inversées du critère :echos (voir echos.rb).
    module Echos
      class << self
        private

        # Inversions (Unites, type :inversee) : valeur = longueur en phones.
        # @return [Array<Repetition>]
        def inversions(poem, cfg)
          niveaux = niveaux_par_phone(poem, cfg)
          units = Inversions.du_poeme(poem).each { |u| u.niveau = niveaux.fetch(u.debut) }
          units.select { |u| u.niveau.positive? }.group_by(&:forme).filter_map do |form, list|
            repetition_inversion(form, list.sort_by(&:debut), cfg)
          end
        end

        # Niveau de chaque syllabe (sans égard à la fin de vers), par l'indice
        # absolu de son premier phone.
        # @return [Hash{Integer => Float}]
        def niveaux_par_phone(poem, cfg)
          debut = 0
          poem.each_with_object({}) do |analysis, table|
            niveaux = NiveauxMots.du_vers(analysis, {}, cfg)
            analysis.sons.each_with_index do |son, i|
              table[debut] = niveaux[i]
              debut += son.phones.size
            end
          end
        end

        def repetition_inversion(form, units, cfg)
          value = Phonemes.de_syllabe(Unites.lectures_inversion(form).first).size.to_f
          pairs = NiveauxMots.paires(units) do |liste|
            liste.each_cons(2).reject { |a, b| a.lecture == b.lecture }.map { |a, b| detail_paire(a, b, value, cfg) }
          end
          repetition(:inversee, form, value, units, pairs) if pairs.any?
        end
      end
    end
  end
end

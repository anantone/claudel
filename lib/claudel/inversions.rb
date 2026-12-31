# frozen_string_literal: true

require_relative 'phonemes'
require_relative 'unites'

module Claudel
  # Les seules unités :inversee d'un poème, celles que lit le critère :echos,
  # dans l'ordre d'Unites.extraire — qui fait aussi une unité par phone et par
  # syllabe, dix fois plus nombreuses, dont ce critère n'a pas l'usage.
  # @private
  module Inversions
    module_function

    # @param poem [Array<Scansion::Accents::Analyse>]
    # @return [Array<Unite>]
    def du_poeme(poem)
      offset = 0
      poem.each_with_index.flat_map do |analysis, indice_vers|
        du_vers(analysis, indice_vers, offset).tap { offset += Phonemes.nombre(analysis) }
      end
    end

    # @param offset [Integer] index absolu (en phones) du début du vers
    # @return [Array<Unite>]
    def du_vers(analysis, indice_vers, offset)
      mots = Unites.table_mots(analysis)
      sons = analysis.sons
      par_syllabe = sons.each_with_index.map do |son, i|
        debut = offset
        offset += son.phones.size
        son.e_caduc ? [] : du_son(son, sons[i + 1], indice_vers, debut, mots[i])
      end
      PartiesMots.noter(par_syllabe, analysis, mots)
    end

    # La syllabe inversée et sa lecture prolongée (voir Unites.unites_du_son).
    def du_son(son, suivant, indice_vers, debut, mot)
      [Unites.unite_inversion(son.phones, indice_vers, debut, mot)].compact +
        Unites.inversion_prolongee(son, suivant, indice_vers, debut, mot)
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :du_vers, :du_son
  end
end

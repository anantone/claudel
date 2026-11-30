# frozen_string_literal: true

#
# phonemes.rb — découpage des syllabes IPA en phones, délégué à scansion
# (Scansion.phones_de, lib/scansion/sons.rb) : un phone peut occuper
# plusieurs codepoints, les marques combinantes (Unicode Mn) restent
# attachées au caractère qui les précède (« ɑ̃ » = 1 phone).
#

module Claudel
  # Découpage de syllabes IPA en phones (voir en-tête).
  module Phonemes
    module_function

    # Découpe une syllabe IPA en phones.
    # @param syl [String] syllabe IPA (ex. "stɑ̃s")
    # @return [Array<String>] ex. ["s", "t", "ɑ̃", "s"]
    def de_syllabe(syl) = Scansion.phones_de(syl)

    # Aplatit une liste de syllabes IPA en phones.
    # @param syls [Array<String>] syllabes IPA
    # @return [Array<String>] phones
    def de_syllabes(syls)
      syls.flat_map { |s| de_syllabe(s) }
    end

    # @param phone [String] un phone (éventuellement multi-codepoints, ex. « ɑ̃ »)
    # @return [Boolean] voyelle (orales + nasales via le caractère de base ;
    #   les glides j ɥ w sont des consonnes) — classe de Scansion::PHONEME_VOYELLE
    def voyelle?(phone)
      Scansion::PHONEME_VOYELLE.match?(phone)
    end
  end
end

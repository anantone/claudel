# frozen_string_literal: true

module Claudel
  # Poème que claudel ne sait pas lire : il le refuse plutôt que d'en donner
  # un score sans valeur. Le message dit pourquoi.
  class HorsDePortee < ArgumentError; end

  # Portée de l'analyse : claudel lit des vers faits de mots séparés.
  #
  # Mots soudés (« Dormirdanstonlit j'enrêvedepuisdesnuits ») : espeak lit
  # bien le son, mais claudel ne voit plus les mots, et la pénalité de mot
  # répété, les mots fonctionnels ignorés, les rimes de fin de mot ne
  # s'appliquent plus. Un poème est refusé quand au moins +NOMBRE_MIN+ mots ont
  # +LETTRES_MIN+ lettres ou plus et font au moins +PART_MIN+ de ses mots. Sur
  # les corpus du lab (contemporain, vers libre, samples, Malherbə), deux
  # poèmes passent la barre (70 % et 86 %) ; le suivant est à 31 %
  # (« hyperconsommation » répété), un poème ordinaire sous 5 %.
  module Portee
    LETTRES_MIN = 16
    PART_MIN = 0.5
    NOMBRE_MIN = 3

    module_function

    # @param textes [Array<String>] les vers
    # @raise [HorsDePortee] si le poème est hors de portée
    def verifier(textes)
      mots = textes.flat_map(&:split).map { |m| m.gsub(/[^[:alpha:]]/, '') }.reject(&:empty?)
      soudes = mots.count { |m| m.size >= LETTRES_MIN }
      return if soudes < NOMBRE_MIN || soudes < PART_MIN * mots.size

      raise HorsDePortee, "mots soudés (#{soudes} mots de #{LETTRES_MIN} lettres ou plus sur #{mots.size}) : " \
                          'claudel lit des vers faits de mots séparés, il ne peut pas évaluer ce poème'
    end
  end
end

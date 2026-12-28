# frozen_string_literal: true

require_relative 'unites'

module Claudel
  # Mots de même racine au-delà du préfixe commun d'Unites.identique_ou_derive? :
  # les mots préfixés (« armée »/« désarmée »). Pénalité de mot des échos : un
  # jeu de dérivation fait écho par sa racine, pas par le son.
  # @private
  module Racines
    # Longueurs de préfixe reconnues : 2 à 4 lettres (« dés-armée »,
    # « sur-passé », « ar-rosée »), pas une seule (« p-rose » rime avec
    # « rose » sans en dériver).
    LONGUEURS_PREFIXE = (2..4)

    module_function

    # @return [Boolean] même mot, dérivé (Unites.identique_ou_derive?), ou mot
    # préfixé : le plus long contient, après un préfixe de 2 à 4 lettres, les
    # +root_min+ premières lettres du plus court (« armée »/« désarmée »,
    # « passé »/« surpassé », « livre »/« délivrant », « code »/« décodé »).
    # L'élision initiale (« l’ », « d’ ») est ignorée (Unites.normaliser_mot).
    def meme_racine?(word1, word2, root_min)
      return false if word1.nil? || word2.nil?

      Unites.identique_ou_derive?(word1, word2, root_min) || prefixe?(word1, word2, root_min)
    end

    def prefixe?(word1, word2, root_min)
      court, long = [word1, word2].map { |w| Unites.normaliser_mot(w) }.sort_by(&:size)
      court.size >= root_min && LONGUEURS_PREFIXE.any? { |n| long[n, root_min] == court[0, root_min] }
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :prefixe?
  end
end

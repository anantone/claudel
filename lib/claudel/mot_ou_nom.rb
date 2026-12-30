# frozen_string_literal: true

module Claudel
  # Dans ce vers, « pas », « rien », « tout », « or », « son », « vers »
  # est-il un nom (« ses pas », « l'or ») ou un mot grammatical (« ne… pas ») ?
  # Les pronoms « rien » et « tout » (« tout est à nous ») comptent avec les
  # noms ; « tout » déterminant ou adverbe (« tout le jour », « tout petit »),
  # non. « tous », « toutes » ne sont jamais des noms.
  #
  # La règle ne regarde que les mots voisins, dans le vers : déterminants,
  # prépositions, listes courtes d'adjectifs et de verbes, terminaisons. Un
  # voisin inconnu laisse la lecture grammaticale.
  # @private
  module MotOuNom
    # Les mots que la règle départage.
    DOUBLES = %w[pas rien tout or son vers].freeze

    # Un mot avec son apostrophe (« l' » ; « aujourd'hui » entier), un nombre,
    # ou un signe ; « est-il » en deux jetons.
    JETON = /aujourd['’]hui|-?\p{L}+['’](?=\p{L})|-?\p{L}+(?:['’](?!\p{L}))?|\p{N}+|[^\p{L}\p{N}\s]/i

    DETERMINANT = /\A(?:une?|l[ea]s?|l['’]|[mts](?:on|a|es)|[nv]otre|[nv]os|leurs?|des|du|aux?|ce|cet|cette|ces|
                       chaque|quelques?|plusieurs|quel(?:le)?s?|deux|trois|quatre|cinq|six|sept|huit|dix|vingt|
                       cent|mille|nuls?|aucuns?|d['’])\z/xi
    # « ne les pas voir » : le, la, les, leur y sont des pronoms.
    PRONOM_OBJET = /\A(?:l[ea]s?|l['’]|leur)\z/i
    NEGATION = /\An(?:e|['’])\z/i
    # Un nom peut suivre ces prépositions sans déterminant (« à pas lents »,
    # « en vers », « de l'eau et de pas »), pas un mot grammatical.
    PREPOSITION = { 'pas' => /\A(?:à|de|en)\z/i, 'or' => /\A(?:en|de|à|d['’]|sans|par|contre|pour)\z/i,
                    'vers' => /\A(?:en|de|à|sans)\z/i, 'son' => /(?!)/ }.freeze
    # « son » n'est déterminant que devant un nom ou un adjectif : devant un de
    # ces mots, une ponctuation ou rien, c'est le nom (« sans son ni lumière »).
    LIAISON = /\A(?:de|du|des|d['’]|qui|qu(?:e|['’])|dont|où|et|ou|ni|en|dans|sur|sous|par|pour|est|ne|n['’]|
                  se|s['’])\z/xi
    # Après « vers », le début d'un complément : c'est la préposition (« en vain
    # vers les lointains »). Après « de pas », la négation parlée (« de pas me voir »).
    COMPLEMENT = /\A(?:une?|l[ea]s?|l['’]|[mts](?:on|a|es)|[nv]otre|[nv]os|leurs?|ces?|cette|cet|
                      moi|toi|soi|lui|elles?|eux|nous|vous)\z/xi
    OBJET = /\A(?:[mts](?:e|['’])|l[ea]s?|l['’]|nous|vous|leur|lui|y|en)\z/i
    ARTICLE = /\A(?:une?|l[ea]|l['’]|ce|[mts]on|[nv]otre|quel)\z/i
    PONCTUATION = /\A[^\p{L}\p{N}]+\z/
    # Ce qui ferme le groupe ; un guillemet ouvrant ou un tiret, non (« son « salut » »).
    FERMANTE = /\A[.,;:!?…»)\]]+\z/
    # « n'en pas parler », « va-t'en vers la mer » : « en » y est un pronom.
    AVANT_EN_PRONOM = /\A-?(?:n(?:e|['’])|[mtsl]['’])\z/i

    # Ce qui, après le mot, le montre nom.
    SUITE_D_UN_NOM = { 'vers' => /\A(?:et|ou|[^\p{L}\p{N}]+)\z/i, 'son' => Regexp.union(FERMANTE, LIAISON),
                       'or' => /\A(?:de|et|ou)\z/i }.freeze

    # Adjectifs qui se placent devant le nom (masculin singulier ; les autres
    # formes par leur terminaison, voir parmi?).
    ANTEPOSES = %w[petit grand beau bel vieux vieil jeune bon mauvais gros long haut nouveau nouvel premier dernier
                   second double seul simple même autre tel pauvre doux triste vain faux vrai large lent moindre
                   meilleur pire noble tendre fier faible sombre rude léger lourd humble cher court profond plein
                   vague brusque demi prochain propre terrible sûr vif fort dur divin saint].freeze
    RANG = /ième?s?\z/
    ACCORD = /\A(?:s|x|e|es|le|les|ne|nes|se|ses)\z/
    INFINITIF = /(?:er|ir|oir|dre|tre|ire|ure)\z/

    module_function

    # Les mots d'un vers, tels que nom? les lit.
    # @return [Array<String>]
    def jetons(vers) = vers.scan(JETON)

    # @param mots [Array<String>] jetons du vers
    # @param rang [Integer] celui d'un des DOUBLES
    # @return [Boolean] nom ou pronom (true), ou mot grammatical
    def nom?(mots, rang)
      mot = mots[rang].downcase
      avant = mots[0...rang]
      suite = mots[(rang + 1)..]
      case mot
      when 'rien' then true
      when 'tout' then Tout.nom?(avant, suite)
      else
        pas_a_pas?(mot, suite) || introduit_en_nom?(mot, avant, suite.first) ||
          nom_selon_la_suite?(mot, avant.last, suite.first)
      end
    end

    def pas_a_pas?(mot, suite) = mot == 'pas' && suite.first(2).map(&:downcase) == %w[à pas]

    # Un déterminant ou une préposition, avec ou sans adjectif avant le mot.
    def introduit_en_nom?(mot, avant, apres)
      return false if avant.empty? || en_pronom?(avant)
      return false if mot == 'pas' && negation?(avant, apres)

      introduit?(mot, avant[-1]) || (apres_adjectif?(mot, avant.last, apres) && introduit?(mot, avant[-2]))
    end

    def en_pronom?(avant) = avant.last.match?(/\Aen\z/i) && avant[-2].to_s.match?(AVANT_EN_PRONOM)

    def negation?(avant, apres) = negation_a_pronom?(avant) || negation_parlee?(avant.last, apres)

    # « ne les pas voir », « ne l'instruit pas ».
    def negation_a_pronom?(avant)
      [2, 3].any? { |n| avant[-n]&.match?(NEGATION) && avant[1 - n].match?(PRONOM_OBJET) }
    end

    def negation_parlee?(avant, apres)
      avant.match?(/\Ade\z/i) && !apres.nil? && (apres.match?(OBJET) || apres.match?(INFINITIF))
    end

    # « l'autre son lambeau » : « son » y est un déterminant.
    def apres_adjectif?(mot, avant, apres)
      return false if mot == 'vers' && apres&.match?(COMPLEMENT)
      return false if mot == 'son' && avant.match?(/\Aautres?\z/i)

      parmi?(avant.downcase, ANTEPOSES) || avant.match?(RANG)
    end

    def introduit?(mot, avant)
      !avant.nil? && (avant.match?(DETERMINANT) || avant.match?(PREPOSITION.fetch(mot)))
    end

    # La préposition « vers » et le déterminant « son » veulent une suite ; la
    # conjonction « or » ouvre la proposition. En fin de vers, rien à tirer
    # pour « vers » (« vers / la mer »).
    def nom_selon_la_suite?(mot, avant, apres)
      return true if mot == 'or' && avant && !avant.match?(PONCTUATION)

      !apres.nil? && apres.match?(SUITE_D_UN_NOM.fetch(mot, /(?!)/))
    end

    # +mot+ est dans +liste+, ou en est une forme accordée (« petites »).
    def parmi?(mot, liste)
      liste.include?(mot) || liste.any? { |m| mot.start_with?(m) && mot[m.size..].match?(ACCORD) }
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :pas_a_pas?, :introduit_en_nom?, :en_pronom?, :negation?, :negation_a_pronom?,
                         :negation_parlee?, :apres_adjectif?, :introduit?, :nom_selon_la_suite?
  end
end

require_relative 'mot_ou_nom/tout'

# frozen_string_literal: true

module Claudel
  module MotOuNom
    # « tout » nom (« le tout », « du tout ») ou pronom (« tout est dit »,
    # « il sait tout »), contre « tout » déterminant ou adverbe (« tout le
    # jour », « tout petit »).
    # @private
    module Tout
      # Après « un tout », « le tout » : ce que « tout » adverbe modifie.
      QUALIFIES = %w[petit autre jeune nouveau premier dernier neuf simple nu blanc noir puissant proche].freeze
      # Après « tout » déterminant (« tout ce qui », « tout mon cœur »).
      DETERMINE = /\A(?:une?|ce|cet|cette|ces|ceci|cela|ça|[mts](?:on|a|es)|[nv]otre|[nv]os|leurs?|autre)\z/i
      # Après « tout » pronom : clitique, préposition, conjonction, relatif.
      OUTIL = /\A(?:n(?:e|['’])|[mts](?:e|['’])|nous|vous|lui|y|en|je|tu|ils?|elles?|on|à|au|aux|de|du|des|d['’]|
                   dans|sur|sous|par|pour|avec|sans|et|ou|ni|mais|car|si|qui|qu(?:e|['’])|dont|où|sauf)\z/xi
      LOCUTION = /\A(?:à\s(?:coup|fait|l['’]\sheure|la\sfois|bon|tour)|de\s(?:suite|même|go|bon)|du\s(?:moins|long)|
                      d['’]\s(?:une?|abord)|en(?!\s(?:moi|toi|lui|elle|eux|nous|vous|ce)(?!\p{L}))|
                      au\s(?:plus|moins|long|bout|fond|bord|haut|bas|rebours)|
                      comme|contre|près|autour|juste|plein)(?!\p{L})/xi

      # Verbes courants dont « tout » est le sujet ou l'objet, et que leur
      # terminaison (DESINENCE) ne montre pas.
      VERBES = %w[est a fut eut soit va vient tient peut veut doit faut sait voit dit fait met prend rend perd vit
                  meurt naît paraît disparaît sort part dort court suit rit finit devient revient semble change passe
                  tombe commence recommence cesse brûle tremble brille chante parle respire repose sommeille pèse
                  croule manque marche tourne coule chancelle porte prouve annonce invite conspire concourt contribue
                  rayonne vibre renaît périt pourrit fleurit frémit gémit concorde dépend perdre prendre rendre mettre
                  dire faire voir savoir avoir être croire comprendre vendre boire vivre craindre détruire connaître
                  recevoir sentir lire écrire finir ouvrir souffrir offrir tenir cède arrive plie succombe vieillit
                  fuit aboutit dût vienne cherche penche éclate existe demande donne trouve importe].freeze
      DESINENCE = /(?:[aâ]i(?:t|ent)|aient|er(?:a|ait|ont)|ra|ront|rait|raient|èrent|vient|tient|duit|truit|sert|vit|
                      parut|met)\z/x
      INFINITIF = /(?:[^ei]er|voir|prendre|tendre|duire|mettre|venir|sentir)\z/
      PAS_INFINITIFS = %w[enfer hiver cher amer pouvoir devoir].freeze
      PARTICIPE = /(?:[éiu]|ée|ie|ue|is|it|rt)s?\z/
      AVOIR = %w[ai as a avons avez ont avais avait avions aviez avaient aura aurai auras auront aurait eu eut ayant
                 avoir].freeze

      module_function

      # @param avant [Array<String>] jetons du vers avant « tout »
      # @param suite [Array<String>] ceux d'après
      def nom?(avant, suite)
        return true if avant.last&.match?(/\Adu\z/i)
        return !qualifie?(suite.first) if avant.last&.match?(ARTICLE)

        pronom?(avant, suite)
      end

      def qualifie?(mot) = !mot.nil? && MotOuNom.parmi?(mot.downcase, QUALIFIES)

      def pronom?(avant, suite)
        apres, ensuite = suite
        return true if apres.nil? || apres.match?(PONCTUATION)
        return false if determinant_ou_adverbe?(suite)
        return verbe?(ensuite) if apres.match?(/\Al(?:[ea]s?|['’])\z/i)

        apres.match?(OUTIL) || verbe?(apres) || participe?(avant, apres)
      end

      def determinant_ou_adverbe?(suite)
        suite.first.match?(DETERMINE) || suite.first(3).join(' ').match?(LOCUTION)
      end

      # « tout change », « tout dire » ; mais « tout homme », « tout bas ».
      def verbe?(mot)
        return false if mot.nil?

        mot = mot.downcase
        VERBES.include?(mot) || mot.match?(DESINENCE) || (mot.match?(INFINITIF) && !PAS_INFINITIFS.include?(mot))
      end

      # « il a tout lâché » ; mais « tout baigné de larmes ».
      def participe?(avant, apres)
        avant.last(3).any? { |m| AVOIR.include?(m.downcase) } && apres.match?(PARTICIPE)
      end

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :qualifie?, :pronom?, :determinant_ou_adverbe?, :verbe?, :participe?
    end
  end
end

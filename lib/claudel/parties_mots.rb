# frozen_string_literal: true

require_relative 'phonemes'

module Claudel
  # Le mot de chaque syllabe, tel que le compare la pénalité de mot (rimes,
  # échos, insistances). C'est la surface du token, sauf pour un verbe suivi de
  # pronoms, que scansion garde d'un seul tenant : chaque syllabe y prend la
  # partie où s'écrit sa voyelle, le verbe ou l'un des pronoms (« voulez-vous » :
  # « voulez », « voulez », « vous » ; « aura-t-il » : « aura », « aura », « il »).
  # Ainsi « vous » rime avec lui-même dans « voulez-vous », et « aura-t-il » ne
  # passe pas pour le même mot que « fera-t-il ». Entre deux parties d'un même
  # verbe à pronoms rien ne compte (meme_forme? : « crois » et « moi » d'un
  # seul « Crois-moi »). Les autres mots à trait
  # d'union restent entiers (« peut-être », « là-bas », « lui-même »), comme tout
  # mot dont scansion ne donne pas les lettres (Analyse#graphies).
  #
  # Les rapports montrent toujours la surface entière (+mot+) ; la partie est
  # dans +partie+ (Unite, occurrences des rimes et des échos, Emplacement).
  # @private
  module PartiesMots
    # Pronoms qui suivent un verbe après un trait d'union (« voulez-vous »,
    # « dis-le-moi »), élidés ou non (« va-t'en », « donnez-m'en ») ; le « t » de
    # « aura-t-il » va avec le pronom qui le suit.
    PRONOMS = %w[je tu il elle on nous vous ils elles ce le la les lui leur moi toi y en].freeze
    ELISION = /\A[mtl]['’]/

    # Surfaces dont le découpage est gardé en mémoire ; au-delà, tout est oublié.
    MEMO_MAX = 50_000

    module_function

    # @param analysis [Scansion::Accents::Analyse]
    # @param mots [Hash{Integer => String}] Unites.table_mots(analysis), si on l'a déjà
    # @return [Hash{Integer => String}] indice de syllabe -> mot comparé ; +mots+
    #   lui-même quand aucun mot du vers n'est découpé (presque toujours)
    def du_vers(analysis, mots = Unites.table_mots(analysis))
      graphies = analysis.graphies
      return mots unless graphies

      table = mots
      analysis.tokens.each do |token|
        parties = decoupe(token) or next
        table = mots.dup if table.equal?(mots)
        (token.debut..token.fin).each { |i| table[i] = partie_de(parties, lettre_voyelle(graphies[i]), token) }
      end
      table
    end

    # Donne sa partie à chaque unité d'un vers, et le début de sa forme (debut_forme).
    # @param par_syllabe [Array<Array<#partie=>>>] les unités de chaque syllabe du vers
    # @param mots [Hash{Integer => String}] Unites.table_mots(analysis)
    # @return [Array] ces unités, à la suite
    def noter(par_syllabe, analysis, mots)
      parties = du_vers(analysis, mots)
      debuts = parties.equal?(mots) ? {} : Unites.debuts_mots(analysis)
      par_syllabe.each_with_index.flat_map do |unites, i|
        forme = debut_forme(mots[i], parties[i], debuts.fetch(i, i))
        unites.each do |u|
          u.partie = parties[i]
          u.debut_forme = forme
        end
      end
    end

    # @return [Integer, nil] première syllabe du verbe à pronoms dont +partie+
    #   est un morceau ; nil pour tout autre mot
    def debut_forme(mot, partie, debut) = partie.equal?(mot) ? nil : debut

    # @return [Boolean] les deux occurrences sont deux parties d'un seul verbe
    # à pronoms (« crois » et « moi » d'un même « Crois-moi ») : la langue les
    # donne ensemble, leur rime ou leur écho ne compte pas. Deux syllabes de
    # la même partie (« vou-lez ») se comparent comme celles de tout mot.
    # @param occ_a, occ_b [#vers, #debut_forme, #partie]
    def meme_forme?(occ_a, occ_b)
      !occ_a.debut_forme.nil? && occ_a.debut_forme == occ_b.debut_forme && occ_a.vers == occ_b.vers &&
        occ_a.partie != occ_b.partie
    end

    # Parties d'un token fait d'un verbe et de pronoms : [[décalage, partie], ...]
    # dans l'ordre, le verbe au décalage 0 ; nil pour tout autre token.
    def decoupe(token)
      surface = token.surface
      return nil unless surface.include?('-') && decoupable?(token)

      memo = (@decoupes ||= {})
      memo.fetch(surface) do
        memo.clear if memo.size >= MEMO_MAX
        memo[surface] = decouper(surface)
      end
    end

    # Le token porte des syllabes, et sa surface est, lettre pour lettre, le
    # texte du vers (pas un nombre lu en lettres).
    def decoupable?(token)
      token.debut && token.fin && token.char_debut &&
        token.char_fin - token.char_debut + 1 == token.surface.size
    end

    # @return [Array<Array(Integer, String)>, nil] voir decoupe
    def decouper(surface)
      morceaux = surface.split('-', -1)
      premier = premier_pronom(morceaux)
      verbe = morceaux.first(premier).join('-')
      return nil if premier == morceaux.size || verbe.empty?

      [[0, verbe.freeze]] + pronoms(morceaux.drop(premier), verbe.size + 1)
    end

    # Rang du premier morceau de la suite de pronoms qui finit la surface (le
    # nombre de morceaux s'il n'y en a pas) ; le premier morceau n'en est jamais.
    def premier_pronom(morceaux)
      rang = morceaux.size
      rang -= 1 while rang > 1 && pronom?(morceaux[rang - 1], suivi: rang < morceaux.size)
      rang
    end

    # « t » ne compte que +suivi+ d'un pronom.
    def pronom?(morceau, suivi:)
      return suivi if morceau.casecmp?('t')

      PRONOMS.include?(morceau.downcase.sub(ELISION, ''))
    end

    # [[décalage, pronom], ...] ; un « t » donne son décalage au pronom qui le suit.
    # @param decalage [Integer] décalage du premier morceau dans la surface
    def pronoms(morceaux, decalage)
      debut = nil
      morceaux.filter_map do |morceau|
        debut ||= decalage
        decalage += morceau.size + 1
        next if morceau.casecmp?('t')

        [debut, morceau.freeze].tap { debut = nil }
      end
    end

    # Lettre (indice dans le vers) où s'écrit la voyelle d'une syllabe ; nil si
    # scansion ne le dit pas.
    # @param graphies [Array<Scansion::Graphie>, nil] morceaux de la syllabe
    def lettre_voyelle(graphies)
      graphies&.find { |g| g.char_debut && Phonemes.voyelle?(g.phones) }&.char_debut
    end

    # La partie où tombe +lettre+ ; le token entier si elle n'est pas en lui.
    def partie_de(parties, lettre, token)
      return token.surface unless lettre&.between?(token.char_debut, token.char_fin)

      decalage = lettre - token.char_debut
      parties.reverse_each.find { |debut, _| debut <= decalage }.last
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :decoupe, :decoupable?, :decouper, :premier_pronom, :pronom?, :pronoms,
                         :lettre_voyelle, :partie_de
  end
end

# frozen_string_literal: true

require_relative 'unites'
require_relative 'mot_ou_nom'
require_relative 'chaines'

module Claudel
  # Ce que vaut une syllabe pour les rimes et les échos, selon son mot (réglage
  # +niveaux_mots+). Un mot grammatical se dit, il fait donc écho, mais moins
  # qu'un nom :
  # - 1 : tout autre mot, et les noms et pronoms « pas », « rien », « tout »,
  #   « or », « son », « vers » (« ses pas », « tout est dit » : MotOuNom) ;
  # - +leger+ : « pas » de la négation, « tout », « toute », « tous », « toutes » ;
  # - +faible+ : les autres mots grammaticaux (Unites.mot_fonctionnel?).
  # En fin de vers, toujours accentuée, un mot grammatical vaut 1 (« ou tout
  # comme » rime avec « la pomme »), sauf « pas » (+pas_fin_de_vers+).
  #
  # Une paire vaut le plus faible de ses deux mots. Un mot faible placé entre
  # deux mots pleins ne défait pas leur écho : voir .paires.
  # @private
  module NiveauxMots
    DEFAUTS = { leger: 0.7, faible: 0.2, pas_fin_de_vers: 0.7 }.freeze
    LEGERS = %w[pas tout toute tous toutes].freeze

    module_function

    # @param classes [Hash{Integer => Symbol}] Positions.classes du vers ; {} :
    #   la fin de vers compte comme le reste (inversions)
    # @param cfg [Hash] niveaux_mots, ignorer_syllabes_fonctionnelles
    # @return [Hash{Integer => Float}] indice de syllabe -> niveau, 1.0 par défaut
    def du_vers(analysis, classes, cfg)
      noms = noms_du_vers(analysis)
      grammaticaux(analysis).each_with_object(Hash.new(1.0)) do |token, niveaux|
        mot = dernier_mot(token)
        nom = noms.include?(token)
        (token.debut..token.fin).each { |i| niveaux[i] = niveau(mot, nom, classes[i], cfg).to_f }
      end
    end

    # Paires de +liste+ (triée), quand ses occurrences n'ont pas toutes le même
    # niveau : à chaque niveau, le bloc rend celles des mots qui le valent au
    # moins, et l'on garde les liens les plus forts.
    # @yieldparam liste [Array<#niveau>]
    # @return [Array<Hash>]
    def paires(liste)
      niveaux = liste.map(&:niveau).uniq
      return yield(liste) if niveaux.size < 2

      Chaines.plus_forts_liens(niveaux.sort.reverse.flat_map { |n| yield(liste.select { |o| o.niveau >= n }) })
    end

    # Tokens grammaticaux qui portent des syllabes.
    def grammaticaux(analysis)
      analysis.tokens.select { |t| t.debut && t.fin && Unites.mot_fonctionnel?(t.surface) }
    end

    # Dernier mot d'un token, sans son élision (« qu'or » -> « or »).
    def dernier_mot(token) = token.surface.to_s.downcase.split(/['’-]/).reject(&:empty?).last

    # Niveau d'un mot grammatical, ou de son double lexical (+nom+).
    def niveau(mot, nom, classe, cfg)
      fin_de_vers = classe == :fin_de_vers
      return fin_de_vers ? 1.0 : 0.0 if cfg[:ignorer_syllabes_fonctionnelles]
      return 1.0 if nom

      niveaux = cfg[:niveaux_mots]
      return mot == 'pas' ? niveaux[:pas_fin_de_vers] : 1.0 if fin_de_vers

      LEGERS.include?(mot) ? niveaux[:leger] : niveaux[:faible]
    end

    # Les tokens du vers que MotOuNom lit comme des noms. La n-ième occurrence
    # d'un mot parmi les tokens est la n-ième parmi les jetons du texte.
    # @return [Set<Scansion::Accents::Token>] comparés par identité
    def noms_du_vers(analysis)
      doubles = analysis.tokens.group_by { |t| dernier_mot(t) }.slice(*MotOuNom::DOUBLES)
      noms = Set.new.compare_by_identity
      return noms if doubles.empty?

      jetons = MotOuNom.jetons(analysis.texte.to_s)
      doubles.reduce(noms) { |set, (mot, tokens)| set.merge(noms_parmi(tokens, mot, jetons)) }
    end

    # Ceux de ces +tokens+, tous du mot +mot+, qui sont des noms.
    def noms_parmi(tokens, mot, jetons)
      rangs = jetons.each_index.select { |i| jetons[i].downcase == mot }
      tokens.first(rangs.size).zip(rangs).filter_map { |token, rang| token if MotOuNom.nom?(jetons, rang) }
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :grammaticaux, :dernier_mot, :niveau, :noms_du_vers, :noms_parmi
  end
end

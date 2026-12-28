# frozen_string_literal: true

module Claudel
  module Criteres
    # Rimes et e caduc prononcé, critère :rimes (voir rimes.rb). Quand le e d'un
    # mot se dit, sa consonne passe à la syllabe suivante : « page » se lit
    # /pa.ʒə/. La rime se compare comme si le e ne se disait pas (/aʒ/) :
    # « page » répond ainsi à « voyagent ». Si le e se dit dans un seul des
    # deux mots, la paire vaut ×facteur_e_dit. Deux mots qui ne sont pareils
    # qu'avec le e dit (« passe » /pa.sə/ et « pas » ; « marche » /maʁ.ʃə/ et
    # « pars ») font un écho : ×facteur_echo_e_dit.
    #
    # L'ordre (rime, puis e dit d'un seul côté, puis écho) vient des réponses
    # d'un lecteur à 24 paires (2026-12-27) ; les deux facteurs sont choisis.
    module Rimes
      class << self
        # Formes qui ne se répètent qu'avec le e dit ; paires consécutives
        # dont les rimes diffèrent.
        # @return [Array<Repetition>] vide si facteur_echo_e_dit est nil ou 0
        def echos_e_dit(occurrences, cfg)
          return [] unless cfg[:facteur_echo_e_dit].to_f.positive?

          groupes = occurrences.map { |o| o.ouverte || o }.group_by(&:forme)
          groupes.filter_map { |form, list| repetition_e_dit(form, list, cfg) }
        end

        # @return [Repetition, nil] nil si aucune paire de rimes différentes
        # (sans e dit, même forme fait même rime)
        def repetition_e_dit(form, list, cfg)
          sorted = list.sort_by { |o| [o.vers, o.debut] }
          value = Phonemes.de_syllabe(form).size.to_f
          pairs = sorted.each_cons(2).filter_map { |a, b| paire_e_dit(a, b, value, cfg) }
          repetition(form, value, sorted, pairs, e_dit: true) if pairs.any?
        end

        def paire_e_dit(occ_a, occ_b, value, cfg)
          return if occ_a.rime == occ_b.rime

          attenuer(paire_de_rimes(occ_a, occ_b, value, cfg), cfg[:facteur_echo_e_dit])
        end

        # Phones qui précèdent le e, quand la syllabe suivante est le e caduc
        # dit qui finit le mot (« pa.ʒə » : 1) ; 0 sinon.
        def attaque_e_dit(verse, syl_idx)
          mot = verse.debut_mot[syl_idx]
          suivante = verse.phones_syl[syl_idx + 1]
          return 0 unless mot && suivante&.last == 'ə' && verse.debut_mot[syl_idx + 1] == mot
          return 0 if verse.debut_mot[syl_idx + 2] == mot

          suivante.size - 1
        end

        # +occ+ et, dans +ouverte+, la même occurrence avec les sons +sons+.
        def avec_ouverte(occ, sons)
          ouverte = occ.dup
          sons.each { |cle, valeur| ouverte[cle] = valeur }
          occ.tap { |o| o.ouverte = ouverte }
        end

        # Paires d'une rime dont des mots ont leur e dit, d'autres non. Une
        # paire mixte pèse facteur_e_dit ; pour qu'elle ne défasse pas une
        # rime pleine (« artificiel »/« ciel », « étoiles » entre les deux),
        # les mots de chaque sorte se suivent aussi entre eux, et l'on garde
        # les liens les plus forts, un de moins que de mots comme partout.
        # @param voisines [Array<Hash>] paires consécutives de +sorted+
        # @return [Array<Hash>]
        def meler_e_dit(voisines, sorted, value, cfg)
          mixtes = voisines.reject { |p| p[:premiere].e_dit == p[:seconde].e_dit }
          return voisines if mixtes.empty?

          pures = sorted.partition(&:e_dit).flat_map { |sorte| paires_voisines(sorte, value, cfg) }
          plus_forts_liens(pures + mixtes.map { |p| attenuer(p, cfg[:facteur_e_dit]) })
        end

        # Les paires les plus fortes qui relient les mots sans boucle.
        def plus_forts_liens(pairs)
          chaines = Hash.new { |h, occ| h[occ] = [occ] }.compare_by_identity
          fortes = pairs.sort_by { |p| [-p[:contribution], *bornes(p)] }
          fortes.select { |p| lien_nouveau?(chaines, p[:premiere], p[:seconde]) }.sort_by { |p| bornes(p) }
        end

        # Réunit les chaînes des deux mots ; faux s'ils sont déjà reliés.
        def lien_nouveau?(chaines, occ_a, occ_b)
          une = chaines[occ_a]
          autre = chaines[occ_b]
          return false if une.equal?(autre)

          une.concat(autre).each { |occ| chaines[occ] = une }
          true
        end

        def bornes(pair) = [pair[:premiere].debut, pair[:seconde].debut]

        # Note le facteur dans +:facteur_e+ et l'applique à la contribution.
        def attenuer(pair, facteur)
          pair.merge(facteur_e: facteur, contribution: pair[:contribution] * facteur)
        end
      end

      # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
      private_class_method :echos_e_dit, :repetition_e_dit, :paire_e_dit, :attaque_e_dit, :avec_ouverte,
                           :meler_e_dit, :plus_forts_liens, :lien_nouveau?, :bornes, :attenuer
    end
  end
end

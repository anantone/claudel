# frozen_string_literal: true

require 'json'
require_relative 'phonemes'
require_relative 'unites'

#
# insistance.rb — assonance et allitération mesurées comme des INSISTANCES LOCALES
# (choix arrêtés le 2026-11-28, d'après des notes de conception qui ne font pas
# partie du gem).
#
# Le premier critère de sons du gem comptait chaque phone répété dans tout le
# poème : il mesurait l'éventail des sons employés (82 % des écarts entre
# poèmes venaient de l'inventaire seul) plutôt que l'effet ponctuel d'un son rapproché.
# Une insistance est un son qui revient plus souvent que prévu dans un espace
# court :
#
# 1. POSITIONS, une par syllabe, lues dans scansion (Analyse#sons) : la
#    voyelle noyau (assonance) et les consonnes de l'attaque (allitération :
#    /bl/ compte pour /b/ et pour /l/, « vɛ.spʁe » a son /p/) ; une syllabe
#    est un essai pour chaque consonne, qu'elle la contienne ou non, et la
#    norme d'une consonne est la part des syllabes qui la contiennent. La coda
#    ne compte pas (voir consonnes_de). Une syllabe en e caduc
#    (Son#e_caduc : « alouet-tes », « traî-tres ») est une position de
#    consonne seulement (Insistance.position?) : son schwa dépend des
#    décisions d'e caduc, pas sa consonne, qui se prononce de toute façon (le
#    second /t/ de « traîtres »). Elle ne compte ni pour les voyelles ni dans
#    la longueur des fenêtres : celles-ci restent en syllabes hors e caducs,
#    et les e caducs qu'elles enjambent s'ajoutent aux positions de consonne.
#    Quand l'e tombe, la consonne passe en coda et ne compte plus (« chan-tent »
#    lu ʃɑ̃t, « pour-pre au » lu puʁpʁ.o). « le », « de », « re- » sont des
#    positions entières. Une lettre isolée (Insistance.lettre_isolee? :
#    « j j j / u u u ») n'est pas une position : épelée, elle tient à la mise
#    en page plus qu'au son.
# 2. FENÊTRE : chaque vers, avec +debord+ syllabes de chaque côté, élargie à
#    +fenetre_min+ syllabes pour les vers courts, prises sur autant de vers
#    voisins qu'il faut (Baudelaire, vers de 5 et 7 : « senteurs » et
#    « splendeur », trois vers plus loin, sont dans une même fenêtre).
#    Ces fenêtres se recouvrent quand les vers sont courts : l'excédent d'une
#    fenêtre est multiplié par min(1, syllabes du vers / +pas_min+), si bien
#    que le score suit la longueur du texte, pas sa coupe en vers.
# 3. SURPRISE d'une suite de k occurrences d'un son sur une étendue de n
#    syllabes : −log10 P(X >= k), X ~ Binomiale(n, p), où p est la fréquence
#    du son à cette position dans la norme du corpus (mixte), et elle seule :
#    un son présent dans tout le poème (sa signature) garde tout son crédit
#    là où il se resserre (le /l/ de dioptre4). Dans chaque
#    fenêtre, pour chaque son présent 3 fois au moins, la meilleure suite (au moins +t_min+). Deux suites
#    entrelacées ne se diluent pas : les occurrences d'une suite d'au moins
#    +entrelacs+ ne sont pas des essais pour les autres sons (« les
#    alouettes lestes » : /l/ et /t/ alternés). Un même son ne compte
#    qu'une fois : deux suites d'un même son qui se chevauchent d'une fenêtre
#    à la voisine se fondent (Insistance::Selection) ; la surprise reste
#    celle de la plus forte si la réunion l'est moins.
# 4. COMBINAISON : par fenêtre, la meilleure insistance de voyelle PLUS la
#    meilleure insistance de consonne — l'effet de « Les sanglots longs / Des
#    violons » tient aux deux ensemble. Le hasard seul produit déjà une
#    certaine surprise, qui croît avec la longueur de la fenêtre : on
#    retranche la moyenne de cette surprise sur des fenêtres tirées au hasard
#    selon la norme, plus +z0+ écarts-types (loi nulle, voir Normes), une
#    fois ; l'excédent va aux deux insistances au prorata de leur poids.
#    Chaque autre insistance de la fenêtre (une deuxième allitération) ajoute
#    ce qui dépasse la loi nulle de sa position seule. La part d'une
#    candidate prise par une fenêtre voisine va à l'insistance qui l'a prise.
# 5. POIDS : une occurrence vaut 1 + +poids_accent+ si sa syllabe porte un
#    accent (ˈ ou ˌ), + +poids_initiale+ si elle ouvre un mot ; une
#    occurrence dont le mot répète (ou dérive d') un mot déjà dans
#    l'insistance vaut ×+penalite_mot+, sauf un mot grammatical (« qui …
#    qui » garde tout son poids ; +penalite_mot_fonctionnel+ rétablit la
#    pénalité). Une occurrence plus riche vaut ×(1 + +poids_richesse+ par
#    partie de syllabe partagée avec une autre occurrence, comme une rime
#    riche : « fleurs / senteurs » la coda, « odeurs / splendeur » la coda et
#    l'attaque). Le poids d'une insistance est la moyenne de ses occurrences,
#    rapportée au poids moyen d'une syllabe du poème.
# Les mots fonctionnels comptent (les /s/ de « ces » et « sur » portent
# l'allitération de Racine). Les familles de sons (labiales, dentales…)
# ne sont pas encore prises en compte.
#
# Fichiers : insistance/statistiques.rb (surprise binomiale, meilleure suite),
# insistance/normes.rb (normes du corpus, loi nulle), insistance/fenetres.rb
# (fenêtres), insistance/selection.rb, insistance/richesse.rb,
# insistance/poids.rb (poids des occurrences), insistance/analyse.rb (un poème).
#
module Claudel
  # Insistances d'un poème (voir l'en-tête).
  module Insistance
    # Une insistance : son (+forme+) à une position (+emplacement+ = :voyelle ou
    # :consonne), ses occurrences (Claudel::Unite, type :phone), +etendue+ en
    # syllabes, +surprise+ (−log10 p), +poids+ (poids relatif des
    # occurrences), +fenetre+ (indice du vers de la fenêtre), +total+ (part
    # de l'excédent de la fenêtre).
    Cas = Struct.new(:emplacement, :forme, :occurrences, :etendue, :surprise, :poids, :fenetre, :total,
                     keyword_init: true)

    # Position d'une syllabe : son de la voyelle (+v+) et son indice absolu en
    # phones, ses consonnes (+consonnes+ : { son => indice absolu }, celles de
    # l'attaque), son +attaque+ et sa +coda+ (phones avant et après la voyelle, pour
    # la richesse), accent, début de mot, mot (la surface), +partie+ (le mot
    # comparé à ceux des autres positions : PartiesMots), et +id_mot+
    # ([vers, première syllabe du mot], plus la partie quand ce n'est pas le
    # mot entier) : deux syllabes d'un même mot (les deux /t/ de « traîtres »)
    # ne sont pas un mot répété.
    # +e_caduc+ : position de consonne seulement (voir l'en-tête, 1).
    Emplacement = Struct.new(:vers, :v, :debut_v, :consonnes, :attaque, :coda, :accent, :initiale, :mot, :id_mot,
                             :e_caduc, :partie, keyword_init: true)

    # Positions : voyelle (assonance) et consonne (allitération).
    EMPLACEMENTS = %i[voyelle consonne].freeze

    # Glides : consonnes seulement en tête de syllabe (« yeux », pas « point »).
    GLIDES = %w[j w ɥ].freeze

    # Mots français d'une lettre (« a », « à », « y », « ô »…) : pas des lettres isolées.
    MOTS_D_UNE_LETTRE = %w[a à y ô o ò ù].freeze

    class << self
      # Insistances retenues (total > 0), par total décroissant.
      # @param poem [Array<Scansion::Accents::Analyse>]
      # @param cfg [Hash] réglages (voir Criteres::Insistances::DEFAUTS[:insistances])
      # @param facteur_mot [#call] (mot1, mot2) -> 1.0 ou pénalité de mot
      # @return [Array<Cas>]
      # @private
      def du_poeme(poem, cfg, facteur_mot)
        Analyse.new(emplacements(poem), cfg, facteur_mot).insistances
      end

      # Une position par syllabe (voir Emplacement), sauf les lettres isolées ;
      # un e caduc n'a pas de voyelle (+v+ nil).
      # @return [Array<Emplacement>]
      # @private
      def emplacements(poem)
        offset = 0
        poem.each_with_index.flat_map do |analysis, verse|
          emplacements_vers(analysis, verse, offset).tap { offset += Phonemes.nombre(analysis) }
        end
      end

      # @return [Boolean] +emplacement+ est une position pour +slot+ (:voyelle
      # ou :consonne) : un e caduc ne l'est que pour la consonne.
      # @private
      def position?(emplacement, slot) = slot == :consonne || !emplacement.e_caduc

      # Sons de +emplacement+ à la position +slot+ : la voyelle (au plus une),
      # ou toutes les consonnes de la syllabe.
      # @return [Array<String>]
      # @private
      def sons_de(emplacement, slot) = slot == :voyelle ? [emplacement.v].compact : emplacement.consonnes.keys

      # @return [Boolean] même mot, aux accents, à la casse, à l'élision et au pluriel
      # près (« maman » / « Mamans », « l'ami » / « amis »), pas un dérivé (« pourpre » / « pourprée »).
      # @private
      def meme_mot?(mot1, mot2)
        return false if mot1.nil? || mot2.nil?

        forme_mot(mot1) == forme_mot(mot2)
      end

      # Forme d'un mot pour meme_mot? : sans accents, casse, élision ni marque du pluriel.
      # @return [String]
      # @private
      def forme_mot(mot) = Unites.normaliser_mot(mot).sub(/[sx]\z/, '')

      # @return [Boolean] les positions +idx+ sont toutes dans des mots
      # grammaticaux (Unites.mot_fonctionnel?)
      # @private
      def mots_fonctionnels?(emplacements, idx) = idx.all? { |i| Unites.mot_fonctionnel?(emplacements[i].partie) }

      # Cas d'une candidate retenue (Analyse), occurrences en Unite :phone
      # (position absolue du phone).
      # @return [Cas]
      # @private
      def cas_de(cand, emplacements)
        Cas.new(emplacement: cand[:emplacement], forme: cand[:snd], occurrences: unites_de(cand, emplacements),
                etendue: cand[:etendue], surprise: cand[:s], poids: cand[:poids], fenetre: cand[:fenetre],
                total: cand[:total])
      end

      def unites_de(cand, emplacements)
        cand[:idx].map do |i|
          e = emplacements[i]
          debut = cand[:emplacement] == :voyelle ? e.debut_v : e.consonnes.fetch(cand[:snd])
          Unite.new(type: :phone, forme: cand[:snd], vers: e.vers, debut: debut, fin: debut, mot: e.mot,
                    partie: e.partie)
        end
      end

      # Normes du corpus (voir Normes.charger).
      # @private
      def normes(cfg) = Normes.charger(cfg)

      # @return [Boolean] lettre isolée, épelée plutôt que dite (« j j j / u u
      # u », « o i s e a u ») : un mot d'une seule lettre qui n'est pas un mot
      # français. Ses syllabes ne font pas d'insistance : elles mesurent la mise
      # en page plus que le son.
      # @private
      def lettre_isolee?(word)
        return false if word.nil? || word.match?(/['’]/) # élision (« l’ », « j’ »), pas une lettre épelée

        lettres = word.downcase.gsub(/[^[:alpha:]]/, '')
        lettres.size == 1 && !MOTS_D_UNE_LETTRE.include?(lettres)
      end

      private

      def emplacements_vers(analysis, verse, offset)
        attributs = attributs_syllabe(analysis, verse)
        analysis.sons.each_with_index.filter_map do |son, i|
          start = offset
          offset += son.phones.size
          attrs = attributs.call(i)
          next if lettre_isolee?(attrs[:mot])

          emplacement_de(son, start, initiale: son.initiale, e_caduc: son.e_caduc, **attrs)
        end
      end

      # Indice de syllabe -> { vers:, accent:, mot:, partie:, id_mot: }.
      def attributs_syllabe(analysis, verse)
        accented = syllabes_accentuees(analysis)
        words = Unites.table_mots(analysis)
        parties = PartiesMots.du_vers(analysis, words)
        debuts = Unites.debuts_mots(analysis)
        lambda do |i|
          { vers: verse, accent: accented.include?(i), mot: words[i], partie: parties[i],
            id_mot: id_mot(verse, debuts.fetch(i, i), words[i], parties[i]) }
        end
      end

      # Dans un verbe suivi de pronoms (« dis-tu »), chaque partie est un mot.
      def id_mot(verse, debut, mot, partie) = partie.equal?(mot) ? [verse, debut] : [verse, debut, partie]

      # Syllabes accentuées (accent de groupe ˈ ou de mot ˌ).
      def syllabes_accentuees(analysis) = analysis.accents | analysis.accents_mots.to_a

      # Un e caduc ne garde que ses consonnes (voir l'en-tête, 1).
      def emplacement_de(son, offset, **attrs)
        phones = son.phones
        noyau = phones.index(son.voyelle) || phones.size
        voyelle = son.voyelle unless son.e_caduc
        Emplacement.new(v: voyelle, debut_v: voyelle && (offset + noyau),
                        consonnes: consonnes_de(phones, noyau, offset),
                        attaque: phones[0...noyau], coda: phones[(noyau + 1)..].to_a, **attrs)
      end

      # { consonne => indice absolu de sa première occurrence } d'une syllabe :
      # toutes celles de l'attaque (« vɛ.spʁe » a son /p/), pas la coda, qui
      # porte moins l'allitération et la rendait trop attendue (/l/ de « sel »,
      # « belle » : le /l/ de dioptre4 ne passait plus). Un glide hors de tête
      # de syllabe n'en est pas une (« pwɛ̃ »).
      def consonnes_de(phones, noyau, offset)
        phones.first(noyau).each_with_index.with_object({}) do |(ph, i), acc|
          next if Phonemes.voyelle?(ph) || (i.positive? && GLIDES.include?(ph))

          acc[ph] ||= offset + i
        end
      end
    end

    # Méthodes internes à ce module : aucune n'est appelée d'ailleurs (voir spec/surface_spec.rb).
    private_class_method :unites_de
  end
end

require_relative 'insistance/statistiques'
require_relative 'insistance/normes'
require_relative 'insistance/selection'
require_relative 'insistance/fenetres'
require_relative 'insistance/richesse'
require_relative 'insistance/poids'
require_relative 'insistance/analyse'

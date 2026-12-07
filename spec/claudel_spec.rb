# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Claudel do
  it 'expose une version' do
    expect(Claudel::VERSION).to match(/\A\d+\.\d+\.\d+\z/)
  end

  it 'refuse un réglage inconnu ou d’un autre genre avant toute scansion' do
    expect(Scansion::Accents).not_to receive(:analyser_lignes)
    expect { described_class.score(['la substance de mort'], config: { proximite_lambdaa: 60 }) }
      .to raise_error(Claudel::ReglageInvalide, /réglage inconnu : proximite_lambdaa/)
    expect { described_class.score(['la substance de mort'], config: { proximite_lambda: 'soixante' }) }
      .to raise_error(ArgumentError, /réglage proximite_lambda : attendu un nombre, reçu "soixante"/)
  end

  it 'refuse autre chose qu’une liste de vers ou d’analyses' do
    expect { described_class.score('la substance de mort') }.to raise_error(ArgumentError, /une liste de vers/)
    expect { described_class.score(nil) }.to raise_error(ArgumentError, /une liste de vers/)
  end

  it 'analyse un poème via scansion' do
    poem = described_class.analyser(['la substance de mort'], mode: :contemporain)
    expect(poem.size).to eq(1)
    expect(poem.first.syllabes).to include('stɑ̃', 'sə') # e de « substance » compté (scansion 1.2 b)
  end

  describe 'nombres écrits en chiffres' do
    let(:vers) { ['en 1852 nous partions'] }

    it 'une année est muette par défaut (lecture prudente), lue avec nombres: :tous' do
      prudente = described_class.analyser(vers, mode: :contemporain).first.syllabes
      tous = described_class.analyser(vers, mode: :contemporain, nombres: :tous).first.syllabes
      expect(prudente.size).to eq(4) # en-nous-par-tions
      expect(tous.size).to be > prudente.size # … mille huit cent cinquante-deux …
      expect(tous.last(3)).to eq(prudente.last(3))
      expect(described_class.analyser(vers, mode: :contemporain, nombres: :prudente).first.syllabes).to eq(prudente)
      expect(described_class.score(vers * 2, mode: :contemporain, nombres: :tous).total_phones)
        .to be > described_class.score(vers * 2, mode: :contemporain).total_phones
    end

    it 'sans nombres:, garde la lecture en cours (Scansion.avec_nombres)' do
      tous = described_class.analyser(vers, mode: :contemporain, nombres: :tous).first.syllabes
      autour = Scansion.avec_nombres(:tous) { described_class.analyser(vers, mode: :contemporain) }
      expect(autour.first.syllabes).to eq(tous)
      expect { described_class.analyser(vers, nombres: :zzz) }.to raise_error(ArgumentError, /lecture des nombres/)
    end
  end
end

RSpec.describe Claudel::Phonemes do
  it 'découpe une syllabe simple' do
    expect(described_class.de_syllabe('la')).to eq(%w[l a])
  end

  it 'traite une voyelle nasale multi-codepoints comme 1 phone' do
    syl = "stɑ\u0303s" # « stɑ̃s » : ɑ + tilde combinant U+0303
    expect(described_class.de_syllabe(syl)).to eq(%w[s t ɑ̃ s])
  end

  it 'attache une barre de liaison (U+0361) au caractère précédent (affriquée t͡ʃ)' do
    expect(described_class.de_syllabe("t\u0361ʃ")).to eq(%w[t͡ ʃ])
  end

  it 'aplatit une liste de syllabes' do
    expect(described_class.de_syllabes(%w[la bɛl])).to eq(%w[l a b ɛ l])
  end

  it 'compte les phones d’un vers analysé' do
    expect(described_class.nombre(fake_analysis(%w[stɑ̃s la], %w[stance la]))).to eq(6)
  end

  it 'classe les phones : voyelle (orale/nasale) vs consonne (glides inclus)' do
    expect(described_class.voyelle?('ɛ')).to be(true)
    expect(described_class.voyelle?("ɑ\u0303")).to be(true) # voyelle nasale
    expect(described_class.voyelle?('ʁ')).to be(false)
    expect(described_class.voyelle?('j')).to be(false) # glide = consonne
  end
end

RSpec.describe Claudel::Unites do
  let(:poem) { [fake_analysis(%w[ʁɛʃ ʃɛʁ], %w[a b])] }

  it 'extrait phones, syllabes et inversées avec positions absolues en phones' do
    units = described_class.extraire(poem)
    phones = units.select { |u| u.type == :phone }
    expect(phones.map(&:forme)).to eq(%w[ʁ ɛ ʃ ʃ ɛ ʁ])
    expect(phones.map(&:debut)).to eq((0..5).to_a)
    expect(units.select { |u| u.type == :syllabe }.map(&:forme)).to eq(%w[ʁɛʃ ʃɛʁ])
    inversees = units.select { |u| u.type == :inversee }
    expect(inversees.map(&:forme)).to eq(%w[ʁɛʃ↔ʃɛʁ ʁɛʃ↔ʃɛʁ]) # même forme pour les deux sens
    expect(inversees.map(&:lecture)).to eq(%w[ʁɛʃ ʃɛʁ])
  end

  it 'ne crée ni syllabe ni inversée pour un e caduc (« les-tes »), mais oui pour « le »' do
    units = described_class.extraire([analysis_words(%w[lə lɛs tə], [['le', 0, 0], ['lestes', 1, 2]])])
    expect(units.select { |u| u.type == :syllabe }.map(&:forme)).to eq(%w[lə lɛs])
    expect(units.select { |u| u.type == :inversee }.map(&:lecture)).to eq(%w[lə lɛs lɛst])
    expect(units.count { |u| u.type == :phone }).to eq(7) # les phones restent
  end

  it 'échange les consonnes autour de la voyelle : « stè-le » … « les-tes » (stɛl ↔ lɛst)' do
    poem = [analysis_words(%w[stɛ lə], [['stèle', 0, 1]]), analysis_words(%w[lɛs tə], [['lestes', 0, 1]])]
    inv = described_class.extraire(poem).select { |u| u.type == :inversee && u.forme == 'lɛst↔stɛl' }
    expect(inv.map { |u| [u.lecture, u.debut, u.fin, u.mot] })
      .to eq([['stɛl', 0, 3, 'stèle'], ['lɛst', 5, 8, 'lestes']])
  end

  it 'Inversions.du_poeme : les seules inversées, dans l’ordre d’extraire' do
    poeme = [analysis_words(%w[stɛ lə lɛs tə], [['stèle', 0, 1], ['lestes', 2, 3]]),
             fake_analysis(%w[ʃɛʁ ʁɛʃ la], %w[chair rêche la])]
    attendues = described_class.extraire(poeme).select { |u| u.type == :inversee }
    expect(attendues.map(&:forme)).to include('lɛst↔stɛl', 'ʁɛʃ↔ʃɛʁ')
    expect(Claudel::Inversions.du_poeme(poeme)).to eq(attendues)
  end

  it 'garde l’ordre de chaque groupe de consonnes (kʁi -> ikʁ, pas iʁk)' do
    expect(described_class.echange_autour_voyelle(%w[k ʁ i])).to eq(%w[i k ʁ])
    expect(described_class.echange_autour_voyelle(%w[s t ɛ l])).to eq(%w[l ɛ s t])
  end

  it 'ne crée pas d’inversée pour une syllabe palindrome' do
    units = described_class.extraire([fake_analysis(['ʁaʁ'], ['a'])])
    expect(units.map(&:type)).not_to include(:inversee)
  end

  it 'ne crée pas d’inversée pour une syllabe d’un seul phone' do
    units = described_class.extraire([fake_analysis(['a'], ['a'])])
    expect(units.map(&:type)).to eq(%i[phone syllabe])
  end

  it 'indexe les occurrences par unité et conserve le mot d’origine' do
    occ = described_class.occurrences(poem)
    expect(occ[[:phone, 'ʁ']].size).to eq(2)
    expect(occ[[:phone, 'ʁ']].map(&:mot)).to eq(%w[a b])
    expect(occ[[:inversee, 'ʁɛʃ↔ʃɛʁ']].size).to eq(2)
  end

  it 'numérote les phones en absolu à travers les vers' do
    poem2 = poem + [fake_analysis(['la'], ['c'])]
    first_of_verse2 = described_class.extraire(poem2).select { |u| u.vers == 1 }.min_by(&:debut)
    expect(first_of_verse2.debut).to eq(6)
  end

  it 'extrait les unités d’un vrai poème scansionné' do
    units = described_class.extraire(Claudel.analyser(['la substance de mort'], mode: :contemporain))
    expect(units.map(&:type)).to include(:phone, :syllabe, :inversee)
    expect(units.map(&:mot)).to all(be_a(String))
  end
end

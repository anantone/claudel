# frozen_string_literal: true

require 'spec_helper'
require 'stringio'

# Trois poèmes entiers du domaine public (spec/fixtures/poemes), scorés par
# toute la chaîne : espeak-ng, scansion, critères, calibration, ligne de
# commande. Aucune valeur attendue n'est gardée : ces specs vérifient des
# propriétés du résultat, vraies quelles que soient les calibrations et les
# normes livrées, et ne lisent aucun fichier hors du gem.
RSpec.describe 'poèmes entiers' do
  dossier = File.expand_path('fixtures/poemes', __dir__)
  chemins = %w[verlaine_chanson_d_automne baudelaire_correspondances rimbaud_marine].to_h do |nom|
    [nom, File.join(dossier, "#{nom}.txt")]
  end
  vers = chemins.transform_values { |f| File.readlines(f, chomp: true).map(&:strip).reject(&:empty?) }
  analyses = Hash.new { |h, nom| h[nom] = Claudel.analyser(vers.fetch(nom)) }
  scores = Hash.new { |h, nom| h[nom] = Claudel.score(analyses[nom]) }

  # Une même rime réunit-elle ces mots de fin de vers ?
  define_method(:rime?) do |nom, *mots|
    scores[nom].criteres[:rimes][:repetitions].any? { |rep| (mots - rep.occurrences.map(&:mot)).empty? }
  end

  define_method(:sortie_de) do |*args|
    ancienne = $stdout
    $stdout = StringIO.new
    code = Claudel.lancer(args)
    [code, $stdout.string]
  ensure
    $stdout = ancienne
  end

  chemins.each do |nom, chemin|
    describe nom do
      it 'donne un score cohérent : moyenne pondérée des densités, somme des apports des vers' do
        r = scores[nom]
        expect(r.vers).to eq(vers[nom].size)
        expect(r.total_phones).to eq(analyses[nom].sum { |a| Claudel::Phonemes.nombre(a) })
        expect(r.criteres.keys).to eq(%i[rimes echos insistances motifs_rythmiques])
        poids = r.criteres.values.sum { |d| d[:poids] }
        expect(r.score).to be_within(1e-12).of(r.criteres.values.sum { |d| d[:poids] * d[:densite] } / poids)
        expect(r.par_vers.size).to eq(r.vers)
        expect(r.par_vers.sum { |pv| pv[:valeur] }).to be_within(1e-9).of(r.score)
        r.criteres.each do |cle, d|
          expect(d[:densite]).to be_within(1e-12).of(d[:brut] / r.total_phones)
          expect(r.par_vers.sum { |pv| pv[:criteres][cle] }).to be_within(1e-6).of(d[:brut])
        end
      end

      it 'donne le même score depuis les vers et depuis leurs analyses, d’une fois sur l’autre' do
        bruts = ->(r) { r.criteres.transform_values { |d| d[:brut] } }
        depuis_vers = Claudel.score(vers[nom])
        encore = Claudel.score(Claudel.analyser(vers[nom]))
        [depuis_vers, encore].each do |r|
          expect(r.score).to eq(scores[nom].score)
          expect(bruts.call(r)).to eq(bruts.call(scores[nom]))
        end
      end

      it 'prend pour chaque critère le poids par défaut du régime détecté' do
        regime = analyses[nom].first.regime
        expect(analyses[nom].map(&:regime).uniq).to eq([regime])
        attendus = Claudel::Criteres.tous.to_h { |c| [c.cle, c.poids_par_defaut(regime)] }
        expect(scores[nom].criteres.transform_values { |d| d[:poids] }).to eq(attendus)
        expect(scores[nom].criteres.values.map { |d| d[:poids_defaut] }).to all(be(true))
      end

      it 'se calibre : z = (densité ajustée − moyenne) / écart-type du corpus, centiles entre 0 et 100' do
        calibration = Claudel::Calibration.reference
        r = Claudel.score(analyses[nom], config: { calibration: calibration })
        expect(r.calibre).to be(true)
        r.criteres.each do |cle, d|
          stat = calibration.stats.fetch(cle)
          expect(d[:densite]).to eq(scores[nom].criteres[cle][:densite])
          # densité ajustée à la longueur des vers pour les critères qui en ont une (rythme)
          ajustee = Claudel::AjustementLongueur.densite(d[:densite], stat[:ajustement_longueur], r.longueur_vers)
          expect(d[:centre_reduit]).to be_within(1e-9).of((ajustee - stat[:moyenne]) / stat[:ecart_type])
          expect(d[:centile]).to be_between(0, 100)
        end
        poids = r.criteres.values.sum { |d| d[:poids] }
        expect(r.score).to be_within(1e-12).of(r.criteres.values.sum { |d| d[:poids] * d[:centre_reduit] } / poids)
        expect(r.centile).to be_between(0, 100)
      end

      it 'se lit par la ligne de commande, avec ou sans le détail des répétitions' do
        code, rapport = sortie_de(chemin)
        expect(code).to eq(0)
        expect(rapport).to include("(#{vers[nom].size} vers, #{scores[nom].total_phones} phones)")
        expect(rapport).to match(/score de densité phonétique : #{format('%.5f', scores[nom].score)}/)
        scores[nom].criteres.each_key { |cle| expect(rapport).to match(/^  #{cle}\s+poids/) }
        code, detail = sortie_de('--diction', '--repetitions', '--calibration', 'reference', chemin)
        expect(code).to eq(0)
        expect(detail).to match(/calibré, en écarts-types.*rimes et rimes internes.*apport par vers/m)
      end
    end
  end

  it 'réunit par la rime les fins de vers de Verlaine et de Baudelaire' do
    [%w[cœur langueur], %w[longs violons], %w[l’automne Monotone], %w[souviens anciens], %w[vais mauvais],
     %w[m’emporte morte]].each do |mots|
      expect(rime?('verlaine_chanson_d_automne', *mots)).to be(true), "rime attendue : #{mots.join(' / ')}"
    end
    [%w[piliers familiers], %w[paroles symboles], %w[unité clarté], %w[confondent répondent],
     %w[d’enfants triomphants]].each do |mots|
      expect(rime?('baudelaire_correspondances', *mots)).to be(true), "rime attendue : #{mots.join(' / ')}"
    end
  end

  it 'lit le sonnet en vers classique et « Marine » en vers contemporain, où il trouve moins de rimes' do
    expect(analyses['baudelaire_correspondances'].first.regime).to eq(:classique)
    expect(analyses['rimbaud_marine'].first.regime).to eq(:contemporain)
    rimes = scores.values_at('baudelaire_correspondances', 'verlaine_chanson_d_automne', 'rimbaud_marine')
                  .map { |r| r.criteres[:rimes][:densite] }
    expect(rimes[2]).to be < rimes[0]
    expect(rimes[2]).to be < rimes[1]
  end
end

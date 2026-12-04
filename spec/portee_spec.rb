# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Claudel::Portee do
  it 'refuse un poème en mots soudés, en disant pourquoi' do
    vers = ['Dormirdanstonlitlongtemps jenrêvedepuisdesnuits', 'Depuisquelquetempsjenrêve toujours']
    expect { described_class.verifier(vers) }.to raise_error(Claudel::HorsDePortee, /mots soudés \(3 mots/)
    expect { Claudel.score(vers) }.to raise_error(Claudel::HorsDePortee)
  end

  it 'laisse passer des mots longs isolés (« hyperconsommation » répété dans un poème ordinaire)' do
    vers = Array.new(4) { |i| "société d’hyperconsommation numéro #{i} de nos jours" }
    expect { described_class.verifier(vers) }.not_to raise_error
  end

  it 'laisse passer un ou deux mots soudés seulement' do
    expect { described_class.verifier(%w[Anticonstitutionnellement Particulièrement]) }.not_to raise_error
  end
end

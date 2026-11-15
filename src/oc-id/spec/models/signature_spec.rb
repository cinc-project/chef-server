require 'spec_helper'

describe Signature do
  let(:expires) { 1.day.from_now.to_i }

  describe 'without a signing secret' do
    it 'refuses a nil secret' do
      expect { Signature.new('jimmy', 'jim@example.com', expires, nil) }.to raise_error(ArgumentError)
    end

    it 'refuses an empty secret' do
      expect { Signature.new('jimmy', 'jim@example.com', expires, '') }.to raise_error(ArgumentError)
    end
  end

  it 'is signed with the application secret, not a settings default' do
    expect(Rails.application.secret_key_base).not_to eq('CHANGE ME')
    expect(Settings.to_hash).not_to have_key(:secret_key_base)
  end
end

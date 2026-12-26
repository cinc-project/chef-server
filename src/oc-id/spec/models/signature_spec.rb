require 'spec_helper'

describe Signature do
  let(:secret) { 'spec signing secret' }
  let(:expires) { 1.day.from_now.to_i }

  def sign(username: 'jimmy', email: 'jim@example.com', expires: self.expires,
           key: secret, payload: nil, purpose: :password_reset)
    Signature.new(username, email, expires, key, payload, purpose: purpose)
  end

  describe 'without a signing secret' do
    it 'refuses a nil secret' do
      expect { sign(key: nil) }.to raise_error(ArgumentError)
    end

    it 'refuses an empty secret' do
      expect { sign(key: '') }.to raise_error(ArgumentError)
    end
  end

  it 'is signed with the application secret, not a settings default' do
    expect(Rails.application.secret_key_base).not_to eq('CHANGE ME')
    expect(Settings.to_hash).not_to have_key(:secret_key_base)
  end

  it 'refuses an unknown purpose' do
    expect { sign(purpose: :anything) }.to raise_error(ArgumentError)
  end

  # Computed outside this class, with only OpenSSL and stdlib JSON:
  #   key = OpenSSL::PKCS5.pbkdf2_hmac('fixed-pair test secret', 'oc_id link signature',
  #                                    1000, 32, OpenSSL::Digest::SHA256.new)
  #   msg = JSON.generate(['password_reset', 'jimmy', 'jim@example.com', 1700000000, nil])
  #   OpenSSL::HMAC.hexdigest('SHA256', key, msg)
  it 'matches a signature computed independently' do
    expect(sign(key: 'fixed-pair test secret', expires: 1700000000).to_s)
      .to eq('644d5d3c29eb4859613aef3a68a735d5b884fbc45dfca19d230ce7fcec66a7b6')
  end

  it 'signs the integer expiry and its string form the same way' do
    expect(sign(expires: expires).to_s).to eq(sign(expires: expires.to_s).to_s)
  end

  describe 'matching' do
    let(:signature) { sign.to_s }

    it 'accepts its own signature' do
      expect(sign.valid_for?(signature)).to be true
    end

    it 'compares them in constant time' do
      expected = signature
      expect(ActiveSupport::SecurityUtils).to receive(:secure_compare).with(expected, expected).and_call_original
      expect(sign.valid_for?(expected)).to be true
    end

    {
      username: 'spock',
      email: 'spock@example.com',
      payload: 'new@example.com',
      key: 'another secret',
    }.each do |field, value|
      it "refuses it when the #{field} differs" do
        expect(sign(field => value).valid_for?(signature)).to be false
      end
    end

    it 'refuses a password-reset signature used as an email change' do
      expect(sign(purpose: :email_change).valid_for?(signature)).to be false
    end

    it 'refuses an array in place of the signature' do
      expect(sign.valid_for?([signature])).to be false
    end

    it 'refuses, without raising, a field that is not valid UTF-8' do
      expect(sign(payload: "a\xFFb@example.com").valid_for?(signature)).to be false
    end

    it 'refuses, without raising, a field that is not a plain string' do
      expect(sign(payload: ["a\xFFb@example.com"]).valid_for?(signature)).to be false
      expect(sign(email: { 'a' => 'b' }).valid_for?(signature)).to be false
    end
  end

  describe 'expiry' do
    it 'refuses an expired link' do
      past = 1.day.ago.to_i
      expect(sign(expires: past).valid_for?(sign(expires: past).to_s)).to be false
    end

    ['', 'tomorrow', "#{1.day.from_now.to_i}x", '-5', nil].each do |bad|
      it "refuses a non-integer expiry (#{bad.inspect})" do
        expect(sign(expires: bad).valid_for?(sign(expires: bad).to_s)).to be false
      end
    end
  end
end

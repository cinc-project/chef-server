require 'spec_helper'

describe PasswordResetMailer, :type => :mailer do
  describe '#password_reset' do
    let(:user) { User.new({ username: 'jimmy', first_name: 'Jimmy', email: 'jim@federation-captains.org' }) }
    let(:expiration) { 1.day.from_now.to_i }
    let(:signature) do
      Signature.new(user.username, user.email, expiration, Rails.application.secret_key_base, purpose: :password_reset)
    end
    subject(:mail) { PasswordResetMailer.password_reset(user) }

    before do
      Timecop.freeze(Time.zone.parse('1970-01-01'))
      allow(Settings).to receive(:email_from_address).and_return('Test <test-from@example.com>')
    end

    after do
      Timecop.return
    end

    it 'sets the from address' do
      expect(mail.from).to eq ['test-from@example.com']
    end

    it 'sends to the user email' do
      expect(mail.to).to eq ['jim@federation-captains.org']
    end

    it 'sets the subject' do
      expect(mail.subject).to eq 'Reset Your Chef Password'
    end

    it 'includes the link' do
      query = { email: user.email, expires: expiration, signature: signature.to_s, username: user.username }.to_query
      expect(mail.body.encoded).to include("http://example.com/id/password-reset?#{query}")
    end
  end
end

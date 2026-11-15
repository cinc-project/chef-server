require 'json'
require 'openssl'

# Signs and checks the links oc-id mails out: password resets and email
# changes. A signature is an HMAC-SHA256 over the link's purpose and fields,
# keyed by a key derived from the server's secret.
class Signature
  PURPOSES = %i(password_reset email_change).freeze

  # The key derivation is pinned here, not taken from Rails' key generator,
  # whose digest changes with config.load_defaults.
  KEY_SALT = 'oc_id link signature'.freeze
  KEY_ITERATIONS = 1000
  KEY_LENGTH = 32

  attr_reader :email, :expiration, :payload, :purpose, :username

  def self.key_for(secret)
    @keys ||= Concurrent::Map.new
    @keys.compute_if_absent(secret) do
      ActiveSupport::KeyGenerator.new(
        secret,
        hash_digest_class: OpenSSL::Digest::SHA256,
        iterations: KEY_ITERATIONS
      ).generate_key(KEY_SALT, KEY_LENGTH)
    end
  end

  def initialize(username, email, expiration, secret_token, payload = nil, purpose:)
    raise ArgumentError, "a signing secret is required" if secret_token.blank?
    raise ArgumentError, "unknown signature purpose: #{purpose.inspect}" unless PURPOSES.include?(purpose)

    @username = username
    @email = email
    @expiration = expiration
    @secret_token = secret_token
    @payload = payload
    @purpose = purpose
  end

  # String representation of signature
  def to_s
    OpenSSL::HMAC.hexdigest('SHA256', self.class.key_for(@secret_token), canonical_string)
  end

  # Lets you compare signature == "some string", in constant time
  def ==(other)
    return false if expires_at.nil? || !signable_text?

    ActiveSupport::SecurityUtils.secure_compare(to_s, other.to_s)
  end

  # Checks if another signature matches and is not expired
  def valid_for?(other)
    self == other && !expired?
  end

  private

  # The mailers pass an integer and the controllers the string from the link,
  # so both are signed as the same integer; anything else is not a valid expiry.
  def expires_at
    value = expiration.to_s
    value.match?(/\A\d+\z/) ? value.to_i : nil
  end

  # Fields can come from a decoded link parameter. oc-id only ever signs
  # plain UTF-8 strings or nil; anything else (an array, invalid UTF-8) can't
  # be a link it sent, and JSON can't always encode it.
  def signable_text?
    [username, email, payload].all? { |f| f.nil? || (f.is_a?(String) && f.valid_encoding?) }
  end

  def canonical_string
    JSON.generate([purpose.to_s, username, email, expires_at, payload])
  end

  def expired?
    Time.zone.now > Time.zone.at(expires_at)
  end
end

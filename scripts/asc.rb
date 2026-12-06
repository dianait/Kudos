# App Store Connect API helpers shared by the scripts in this folder.
# Needs ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH (see scripts/README.md).
require 'openssl'; require 'base64'; require 'json'; require 'net/http'

def fail!(msg) warn "\e[1;31m✖ #{msg}\e[0m"; exit 1 end
def step(msg) puts "\n\e[1;33m▸ #{msg}\e[0m" end

def token
  b64 = ->(s) { Base64.urlsafe_encode64(s, padding: false) }
  key = OpenSSL::PKey::EC.new(File.read(File.expand_path(ENV.fetch('ASC_KEY_PATH'))))
  now = Time.now.to_i
  head = b64.({ alg: 'ES256', kid: ENV.fetch('ASC_KEY_ID'), typ: 'JWT' }.to_json)
  body = b64.({ iss: ENV.fetch('ASC_ISSUER_ID'), iat: now, exp: now + 600, aud: 'appstoreconnect-v1' }.to_json)
  # JWT wants the raw r|s signature, OpenSSL gives DER.
  der = key.sign(OpenSSL::Digest::SHA256.new, "#{head}.#{body}")
  sig = OpenSSL::ASN1.decode(der).value.map { |i| i.value.to_s(2).rjust(32, "\0") }.join
  "#{head}.#{body}.#{b64.(sig)}"
end

def api(method, path, data = nil)
  uri = URI("https://api.appstoreconnect.apple.com/v1#{path}")
  req = Net::HTTP.const_get(method.capitalize).new(uri)
  req['Authorization'] = "Bearer #{token}"
  req['Content-Type'] = 'application/json'
  req.body = { data: data }.to_json if data
  res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |h| h.request(req) }
  json = res.body.to_s.empty? ? {} : JSON.parse(res.body)
  fail!("#{method} #{path}\n#{JSON.pretty_generate(json['errors'])}") unless res.is_a?(Net::HTTPSuccess)
  json['data']
end

def app_for(bundle_id)
  api('GET', "/apps?filter[bundleId]=#{bundle_id}").first or fail!("No app with bundle id #{bundle_id}")
end

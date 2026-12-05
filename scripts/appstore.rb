# Sends a TestFlight build to App Review. Called by scripts/appstore.sh.
# Usage: ruby appstore.rb <bundle id> <version> <notes file>
require 'openssl'; require 'base64'; require 'json'; require 'net/http'

BUNDLE_ID, VERSION, NOTES_FILE = ARGV
NOTES = File.read(NOTES_FILE).strip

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

rel = ->(type, id) { { data: { type: type, id: id } } }

app = api('GET', "/apps?filter[bundleId]=#{BUNDLE_ID}").first or fail!("No app with bundle id #{BUNDLE_ID}")

step "Build"
build = api('GET', "/builds?filter[app]=#{app['id']}&filter[preReleaseVersion.version]=#{VERSION}" \
                   "&filter[processingState]=VALID&filter[expired]=false&sort=-uploadedDate&limit=1").first
build or fail!("No processed TestFlight build of #{VERSION}. Run scripts/testflight.sh first")
puts "#{VERSION} (#{build['attributes']['version']})"

step "App Store version #{VERSION}"
version = api('GET', "/apps/#{app['id']}/appStoreVersions?filter[versionString]=#{VERSION}&filter[platform]=IOS").first
version ||= api('POST', '/appStoreVersions', {
  type: 'appStoreVersions',
  attributes: { platform: 'IOS', versionString: VERSION, releaseType: 'AFTER_APPROVAL' },
  relationships: { app: rel.('apps', app['id']) }
})
state = version['attributes']['appStoreState']
fail!("#{VERSION} is #{state}, nothing to send") unless %w[PREPARE_FOR_SUBMISSION DEVELOPER_REJECTED REJECTED METADATA_REJECTED].include?(state)
puts "#{state}, released as soon as Apple approves it"

step "What's New"
api('GET', "/appStoreVersions/#{version['id']}/appStoreVersionLocalizations").each do |loc|
  api('PATCH', "/appStoreVersionLocalizations/#{loc['id']}",
      { type: 'appStoreVersionLocalizations', id: loc['id'], attributes: { whatsNew: NOTES } })
  puts loc['attributes']['locale']
end

api('PATCH', "/appStoreVersions/#{version['id']}/relationships/build", { type: 'builds', id: build['id'] })

print "\nSend Kudos #{VERSION} (#{build['attributes']['version']}) to App Review? [y/N] "
exit 1 unless $stdin.gets.to_s.strip.downcase == 'y'

step "App Review"
submission = api('GET', "/reviewSubmissions?filter[app]=#{app['id']}&filter[platform]=IOS&filter[state]=READY_FOR_REVIEW").first
submission ||= api('POST', '/reviewSubmissions',
                   { type: 'reviewSubmissions', attributes: { platform: 'IOS' }, relationships: { app: rel.('apps', app['id']) } })
api('POST', '/reviewSubmissionItems', {
  type: 'reviewSubmissionItems',
  relationships: { reviewSubmission: rel.('reviewSubmissions', submission['id']),
                   appStoreVersion: rel.('appStoreVersions', version['id']) }
})
api('PATCH', "/reviewSubmissions/#{submission['id']}",
    { type: 'reviewSubmissions', id: submission['id'], attributes: { submitted: true } })
puts "Kudos #{VERSION} is waiting for review. It goes live on the App Store once Apple approves it"

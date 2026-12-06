# Sends a TestFlight build to App Review. Called by scripts/appstore.sh.
# Usage: ruby appstore.rb <bundle id> <version> <notes file>
require_relative 'asc'

BUNDLE_ID, VERSION, NOTES_FILE = ARGV
NOTES = File.read(NOTES_FILE).strip

rel = ->(type, id) { { data: { type: type, id: id } } }

app = app_for(BUNDLE_ID)

step "Build"
# The newest upload of this version. Right after an upload it is still
# processing: wait for it rather than sending an older build to review.
newest = lambda do
  api('GET', "/builds?filter[app]=#{app['id']}&filter[preReleaseVersion.version]=#{VERSION}" \
             "&filter[expired]=false&sort=-uploadedDate&limit=1&fields[builds]=version,processingState").first
end
build = newest.call
build or fail!("No TestFlight build of #{VERSION}. Run scripts/testflight.sh first")
40.times do
  break unless build['attributes']['processingState'] == 'PROCESSING'
  puts "#{VERSION} (#{build['attributes']['version']}) is still processing, waiting…"
  sleep 60
  build = newest.call
end
processing = build['attributes']['processingState']
fail!("#{VERSION} (#{build['attributes']['version']}) is #{processing}, not ready for review") unless processing == 'VALID'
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
next_version = VERSION.split('.').map(&:to_i).tap { |parts| parts[-1] += 1 }.join('.')
puts "Next TestFlight builds need a new version: scripts/set-version.sh #{next_version} (in a PR)"

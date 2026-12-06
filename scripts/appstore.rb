# Sends a TestFlight build to App Review. Called by scripts/appstore.sh.
# Usage: ruby appstore.rb <bundle id> <version> <notes file> [build number]
# With a build number it waits for that build: right after an upload it takes
# a few minutes to show in App Store Connect, and then it is still processing.
require_relative 'asc'

BUNDLE_ID, VERSION, NOTES_FILE, BUILD = ARGV
NOTES = File.read(NOTES_FILE).strip
# Apple refuses emoji in "What's New", and only after everything else is set up.
emoji = NOTES.scan(/[🀀-🿿☀-➿️]/).uniq
fail!("\"What's New\" can't contain emoji: #{emoji.join(' ')}") unless emoji.empty?

rel = ->(type, id) { { data: { type: type, id: id } } }

app = app_for(BUNDLE_ID)

step "Build"
# The newest upload of this version (or the given build), once processed.
newest = lambda do
  api('GET', "/builds?filter[app]=#{app['id']}&filter[preReleaseVersion.version]=#{VERSION}" \
             "&filter[expired]=false&sort=-uploadedDate&limit=1&fields[builds]=version,processingState").first
end
build = newest.call
waiting = ->(b) { b.nil? || (BUILD && b['attributes']['version'] != BUILD) || b['attributes']['processingState'] == 'PROCESSING' }
40.times do
  break unless waiting.(build)
  puts "Waiting for #{VERSION} (#{BUILD || build['attributes']['version']}) to finish processing…"
  sleep 60
  build = newest.call
end
build or fail!("No TestFlight build of #{VERSION}. Run scripts/testflight.sh first")
fail!("Build #{BUILD} of #{VERSION} didn't show up in App Store Connect") if BUILD && build['attributes']['version'] != BUILD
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

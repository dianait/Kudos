# Fails when a version can no longer get TestFlight builds: once Apple has
# approved a version (released or waiting to be), App Store Connect closes
# its "train" and rejects every new upload with that version number. Checked
# before archiving, so it fails in seconds instead of after the upload.
# Usage: ruby version-open.rb <bundle id> <version>
require_relative 'asc'

BUNDLE_ID, VERSION = ARGV
CLOSED = %w[PENDING_DEVELOPER_RELEASE PENDING_APPLE_RELEASE PROCESSING_FOR_APP_STORE
            READY_FOR_DISTRIBUTION READY_FOR_SALE REPLACED_WITH_NEW_VERSION].freeze

app = app_for(BUNDLE_ID)
version = api('GET', "/apps/#{app['id']}/appStoreVersions?filter[versionString]=#{VERSION}&filter[platform]=IOS").first
state = version && version['attributes']['appStoreState']
if CLOSED.include?(state)
  parts = VERSION.split('.').map(&:to_i)
  parts[-1] += 1
  fail!("#{VERSION} is already approved on the App Store (#{state}): it takes no new builds.\n" \
        "  Raise the version in a PR first: scripts/set-version.sh #{parts.join('.')}")
end
puts "#{VERSION} is open for new builds"

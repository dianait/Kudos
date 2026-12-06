# Prints the highest build number uploaded to App Store Connect for the app
# (any version, processing or not), or 0 when there is none. testflight.sh
# bumps from it, so builds from the Mac and from CI never reuse a number.
# Usage: ruby uploaded-build.rb <bundle id>
require_relative 'asc'

app = app_for(ARGV.fetch(0))
builds = api('GET', "/builds?filter[app]=#{app['id']}&sort=-uploadedDate&limit=200&fields[builds]=version")
puts builds.map { |b| b['attributes']['version'].to_i }.max || 0

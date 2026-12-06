# Development certificates of the team. On CI, xcodebuild creates a new one
# on every run (the runner's keychain starts empty); the workflow lists them
# before archiving and revokes the new ones afterwards, so they don't pile
# up. Uploaded builds are signed for distribution and are not affected.
#
# Usage: ruby dev-certs.rb list                 → one id per line
#        ruby dev-certs.rb revoke-new <file>    → revoke those not in <file>
require_relative 'asc'

def development_ids
  api('GET', '/certificates?filter[certificateType]=DEVELOPMENT,IOS_DEVELOPMENT&limit=200&fields[certificates]=name')
    .map { |c| c['id'] }
end

case ARGV[0]
when 'list'
  puts development_ids
when 'revoke-new'
  before = File.readlines(ARGV.fetch(1), chomp: true)
  (development_ids - before).each do |id|
    api('DELETE', "/certificates/#{id}")
    puts "Revoked development certificate #{id}"
  end
else
  fail!('Usage: ruby dev-certs.rb list | revoke-new <file>')
end

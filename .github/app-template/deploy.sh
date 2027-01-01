#!/usr/bin/env bash
# Builds and starts a new app the way Render does: production, render.yaml's variables and one empty database.
set -o errexit -o pipefail

createdb template_app_deploy
eval "$(ruby -ryaml -rshellwords -rsecurerandom -e '
  service = YAML.load_file("render.yaml")["services"].first
  service["envVars"].each do |variable|
    value = variable["value"] || (variable["fromDatabase"] ? ARGV.first : SecureRandom.base64(32))
    value = "first@example.com" if variable["key"] == "FIRST_USER_EMAIL"
    puts "export #{variable["key"]}=#{value.shellescape}"
  end
  puts "build=#{service["buildCommand"].shellescape} start=#{service["startCommand"].shellescape} health=#{service["healthCheckPath"]}"
' "postgres://$PGUSER:$PGPASSWORD@$PGHOST/template_app_deploy")"
export RAILS_ENV=production PORT=10000

rm -f config/master.key
bash -c "$build"
bash -c "$build" # A redeploy
bin/rails runner 'raise "Expected one user with a role" unless User.pluck(:email) == ["first@example.com"] && User.first.ct_role'

bash -c "exec $start" &
server=$!
trap 'kill "$server"' EXIT
curl --silent --show-error --fail --output /dev/null --retry 30 --retry-delay 1 --retry-connrefused "http://localhost:$PORT$health"
curl --silent --show-error --fail --output /dev/null "http://localhost:$PORT/users/sign_in"

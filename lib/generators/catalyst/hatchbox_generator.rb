require "rails/generators"

module Catalyst
  module Generators
    class HatchboxGenerator < Rails::Generators::Base
      desc "Copies the Catalyst Hatchbox deploy scripts (.hatchbox/) into the app and records their checksum"

      def copy_deploy_config
        Catalyst::ConfigDeploySync.sync!

        say "\n✅ Hatchbox deploy scripts copied to .hatchbox/ (checksum in #{Catalyst::ConfigDeploySync::MARKER_FILE})"
        say "👉 Set these in your Hatchbox environment:"
        say "   APP_NAME, HATCHBOX_APP_ID, APP_URL, SLACK_WEBHOOK_URL"
        say "   Optional deploy markers: SENTRY_AUTH_TOKEN, SENTRY_URL, SENTRY_ORG"
        say "⚙️  Commit .hatchbox/ and #{Catalyst::ConfigDeploySync::MARKER_FILE}. " \
          "Rerun `rails catalyst:deploy_config:sync` after Catalyst updates them.\n"
      end
    end
  end
end

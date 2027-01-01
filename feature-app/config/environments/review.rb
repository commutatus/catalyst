# PR review apps (see fly.review.toml and .github/workflows/review-app.yml). Behaves like staging.
require_relative "staging"

Rails.application.configure do
  # db:seed (and db:prepare on an empty database) loads review-app seeds instead of db/seeds.rb.
  config.paths["db/seeds.rb"] = "db/seeds/review.rb"

  # Only development credentials are committed, so the Postmark token comes from a Fly secret.
  config.action_mailer.postmark_settings = {api_token: ENV.fetch("POSTMARK_API_TOKEN", nil)}
  config.action_mailer.default_url_options = {host: ENV.fetch("APP_HOST", "localhost"), protocol: "https"}

  # The review-app workflow provides one OpenRouter key, under the name of its GitHub secret.
  ENV["CATALYST_AI_API_KEY"] ||= ENV["CATALYST_AI_OPENROUTER_API_KEY"]
  ENV["CATALYST_AI_TRANSCRIPTION_API_KEY"] ||= ENV["CATALYST_AI_OPENROUTER_API_KEY"]

  # Uploads go to the app's Tigris bucket (see the workflow) so they survive redeploys.
  config.active_storage.service = :tigris

  # Lookbook is served at /lookbook (see routes.rb); ViewComponent only enables previews in development and test by default.
  config.view_component.previews.enabled = true

  # Review apps run on a single machine, so an in-process store is enough for fragment
  # caching and the controller rate limits (staging's default file store would also work,
  # but this avoids tmp/cache disk I/O on every request).
  config.cache_store = :memory_store, {size: 64.megabytes}
end

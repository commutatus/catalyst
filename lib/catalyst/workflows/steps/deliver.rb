module Catalyst
  module Workflows
    module Steps
      # Sends the rows found so far to the workflow's owner. Recipients are deliberately not configurable: a workflow is
      # created by chatting with Catalyst AI, and letting stored data name any address would turn one prompt into a
      # recurring export to a stranger.
      class Deliver < Base
        CHANNELS = %w[email in_app].freeze
        DEFAULT_ROWS_SHOWN = 50
        MAX_ROWS_SHOWN = 100
        PARTIAL = "catalyst/workflows/report"

        describe "Sends the records found to the workflow's owner.",
          channel: "#{CHANNELS.join("|")} (in_app posts to the owner's Catalyst AI conversations)",
          subject: "optional subject or title, at most 150 characters (default: the workflow name)",
          intro: "optional sentence shown above the table, at most #{MAX_TEXT_LENGTH} characters",
          rows_shown: "rows listed in the message, 1-#{MAX_ROWS_SHOWN} (default #{DEFAULT_ROWS_SHOWN}); the total is always shown"

        def call(context)
          report = build_report(context)
          if context.preview?
            context.deliveries << delivery_entry(context, report)
            return {previewed: true}
          end

          raise Error, "the owner has no email address to deliver to" if channel == "email" && context.owner.try(:email).blank?

          (channel == "email") ? deliver_email(context, report) : deliver_in_app(context, report)
          context.deliveries << delivery_entry(context, report)
          {channel:, rows_shown: report[:rows].size}
        end

        private

        def delivery_entry(context, report)
          {channel:, to: recipient_label(context.owner), subject: report[:title], rows_shown: report[:rows].size}
        end

        def channel = config.fetch("channel", "email")

        def validate
          error("channel must be #{CHANNELS.to_sentence(last_word_connector: " or ")}") unless CHANNELS.include?(channel)
          error("in_app needs Catalyst AI conversations to be installed") if channel == "in_app" && !in_app_available?
          text_setting("subject", max: 150)
          text_setting("intro")
          rows_shown
        end

        def rows_shown = integer_setting("rows_shown", range: 1..MAX_ROWS_SHOWN, default: DEFAULT_ROWS_SHOWN)

        def recipient_label(owner) = (channel == "email") ? owner.try(:email) : "#{owner.try(:full_name) || "owner"} (in app)"

        # Plain strings and numbers only: the report goes through ActiveJob serialization on its way to the mailer.
        def build_report(context)
          {
            title: config["subject"].presence || context.workflow_name,
            intro: config["intro"].to_s,
            model_name: context.ct_model.name.titleize.pluralize,
            total_count: context.total_count,
            generated_at: context.now.strftime("%a %d %b %Y, %H:%M %Z"),
            columns: context.columns.to_a,
            rows: context.rows.first(rows_shown).map { |row| {"values" => row.values.transform_values { |value| format_value(value) }, "url" => row.url} },
            index_url: index_url(context.ct_model)
          }
        end

        def format_value(value)
          case value
          when nil then ""
          when Time, DateTime, ActiveSupport::TimeWithZone then value.strftime("%d %b %Y %H:%M")
          when Date then value.strftime("%d %b %Y")
          when Array then value.join(", ")
          else value.to_s.truncate(200)
          end
        end

        def index_url(ct_model)
          base = Rails.application.credentials[:be_url]
          "#{base}#{Catalyst::Engine.mount_path}/#{ct_model.route_key}" if base.present?
        end

        def deliver_email(context, report)
          Catalyst.send_email(
            to: context.owner.email,
            subject: report[:title],
            partial_file_path: PARTIAL,
            partial_locals: {report: report.deep_stringify_keys},
            button_text: ("Open #{report[:model_name]}" if report[:index_url]),
            button_link: report[:index_url]
          )
        end

        def deliver_in_app(context, report)
          html = ApplicationController.render(partial: PARTIAL, locals: {report: report.deep_stringify_keys, layout: :list})
          conversation = Catalyst::BotConversation.create!(user: context.owner, title: report[:title].truncate(100))
          conversation.ct_bot_messages.create!(role: :assistant, status: :success, content: html)
        end

        def in_app_available?
          defined?(Catalyst::BotConversation) && Catalyst::BotConversation.table_exists?
        rescue ActiveRecord::ActiveRecordError
          false
        end
      end
    end
  end
end

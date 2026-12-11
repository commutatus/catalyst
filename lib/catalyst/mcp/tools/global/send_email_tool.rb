module Catalyst
  module Mcp
    module Tools
      module Global
        class SendEmailTool < Base
          tool_name "send_email"
          description "Send an email to yourself (the currently authenticated user) using the platform email system. " \
                      "cc and bcc must be users of this app."
          input_schema({
            type: "object",
            properties: {
              subject: {type: "string", description: "Email subject line"},
              body: {type: "string", description: "Email body text"},
              cc: {type: %w[string array], items: {type: "string"}, description: "CC email address(es) of app users"},
              bcc: {type: %w[string array], items: {type: "string"}, description: "BCC email address(es) of app users"},
              button_text: {type: "string", description: "Text for the call-to-action button in the email"},
              button_link: {type: "string", description: "URL the call-to-action button links to"}
            },
            required: ["subject"]
          })
          annotations WRITE_ONLY_ANNOTATIONS

          class << self
            def perform(args, _server_context)
              user = ::Current.user
              raise ArgumentError, "No authenticated user to send the email to" if user.blank?

              email = user.email if user.respond_to?(:email)
              raise ArgumentError, "The current user has no email address" if email.blank?

              cc = Catalyst::Recipients.parse(args["cc"])
              bcc = Catalyst::Recipients.parse(args["bcc"])
              unknown = Catalyst::Recipients.unknown(cc + bcc)
              raise ArgumentError, "cc and bcc must be users of this app (unknown: #{unknown.join(", ")})" if unknown.any?

              Catalyst.send_email(
                to: email,
                subject: args["subject"],
                body: args["body"],
                cc: cc.presence,
                bcc: bcc.presence,
                button_text: args["button_text"],
                button_link: args["button_link"]
              )
              {message: "Email sent to #{email}", subject: args["subject"]}
            end
          end
        end
      end
    end
  end
end

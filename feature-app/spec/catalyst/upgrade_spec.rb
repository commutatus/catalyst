require "rails_helper"
require "catalyst/upgrade"
require "rake"

RSpec.describe "catalyst:upgrade codemod" do
  describe Catalyst::Upgrade::Rewriter do
    subject(:rewriter) { described_class.new(host_concerns: %w[CmAdmin::BlogPost CmAdmin::Billing CmAdmin::Billing::Invoice]) }

    def rewrite(content, path: "app/models/thing.rb", admin_concern: false)
      rewriter.rewrite(path, content, admin_concern:)
    end

    describe "admin concerns" do
      it "moves the concern into Catalyst::Admin without re-indenting it" do
        source = <<~RUBY
          module CmAdmin
            module BlogPost
              extend ActiveSupport::Concern

              NOTE = <<-TEXT
            kept as written
              TEXT
            end
          end
        RUBY

        expect(rewrite(source, admin_concern: true)).to eq(<<~RUBY)
          module Catalyst
            module Admin::BlogPost
              extend ActiveSupport::Concern

              NOTE = <<-TEXT
            kept as written
              TEXT
            end
          end
        RUBY
      end

      it "handles nested namespaces and the compact form" do
        expect(rewrite("module CmAdmin\n  module Billing\n    module Invoice\n    end\n  end\nend\n", admin_concern: true))
          .to start_with("module Catalyst\n  module Admin::Billing\n    module Invoice")
        expect(rewrite("module CmAdmin::BlogPost\nend\n", admin_concern: true)).to eq("module Catalyst::Admin::BlogPost\nend\n")
      end

      it "rewrites references to host and engine concerns" do
        source = "include CmAdmin::BlogPost\ninclude CmAdmin::Billing::Invoice\ninclude CmAdmin::ApiToken\ninclude CmAdmin::PaperTrailAssociations\n"

        expect(rewrite(source)).to eq(
          "include Catalyst::Admin::BlogPost\ninclude Catalyst::Admin::Billing::Invoice\n" \
          "include Catalyst::Admin::ApiToken\ninclude Catalyst::PaperTrailAssociations\n"
        )
      end
    end

    describe "constants" do
      it "renames prefixed engine models and constants everywhere, strings included" do
        source = %(CmRole.find(1)\n::CmPermission.all\nhas_many :x, class_name: "CtUserGroup"\nCmApi::Base\nCmAdmin.config\n)

        expect(rewrite(source)).to eq(
          %(Catalyst::Role.find(1)\n::Catalyst::Permission.all\nhas_many :x, class_name: "Catalyst::UserGroup"\nCatalyst::Api::Base\nCatalyst.config\n)
        )
      end

      it "moves API contracts and blueprints into Catalyst::Api" do
        source = <<~RUBY
          Contracts::CmApi::CmComments::CreateContract.new
          Blueprints::CmApi::CmCommentBlueprint.render_as_hash(comment)
          Blueprints::CmApi::CmSupportTicketBlueprint.render_as_hash(ticket)
          Blueprints::CmApi::CmProjectBlueprint.render_as_hash(project)
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          Catalyst::Api::Comments::CreateContract.new
          Catalyst::Api::CommentBlueprint.render_as_hash(comment)
          Catalyst::Api::SupportTicketBlueprint.render_as_hash(ticket)
          Catalyst::Api::ProjectBlueprint.render_as_hash(project)
        RUBY
      end

      it "rewrites transitional CtApi constants" do
        source = <<~RUBY
          CtApi::Base
          Contracts::CtApi::CtComments::CreateContract.new
          Blueprints::CtApi::CtCommentBlueprint.render_as_hash(comment)
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          Catalyst::Api::Base
          Catalyst::Api::Comments::CreateContract.new
          Catalyst::Api::CommentBlueprint.render_as_hash(comment)
        RUBY
      end

      it "removes resource prefixes inside Catalyst::Api" do
        source = <<~RUBY
          CmApi::CmSupportTickets::UpdateTicket.call
          CmApi::CmSupportTicketsController
          CmApi::ContractErrorFormatter.format_contract_errors(errors)
          Catalyst::Api::CtSupportTickets::SyncComment.call
          Catalyst::Api::CtSupportTicketsController
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          Catalyst::Api::SupportTickets::UpdateTicket.call
          Catalyst::Api::SupportTicketsController
          Catalyst::Api::ContractErrorFormatter.format_contract_errors(errors)
          Catalyst::Api::SupportTickets::SyncComment.call
          Catalyst::Api::SupportTicketsController
        RUBY
      end

      it "rewrites nested API module and controller definitions" do
        source = <<~RUBY
          module CmApi
            module CmSupportTickets
              class SyncComment
              end
            end
          end
          module CmApi
            class CmSupportTicketsController
            end
          end
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          module Catalyst::Api
            module SupportTickets
              class SyncComment
              end
            end
          end
          module Catalyst::Api
            class SupportTicketsController
            end
          end
        RUBY
      end

      it "rewrites API controller targets independently of URL paths" do
        source = <<~RUBY
          post "cm_support_tickets/:id/update_ticket", to: "/cm_api/cm_support_tickets#update_ticket"
          post "ct_support_tickets/:id/update_ticket", to: "api/ct_support_tickets#update_ticket"
          post "ct_support_tickets/:id/update_ticket", to: "catalyst/api/ct_support_tickets#update_ticket"
          get "/api-docs/v1/swagger.yaml", to: "cm_api/api_docs#swagger_v1"
          url = "/cm_api/cm_support_tickets/\#{ticket_id}/sync_comment"
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          post "ct_support_tickets/:id/update_ticket", to: "/catalyst/api/support_tickets#update_ticket"
          post "ct_support_tickets/:id/update_ticket", to: "api/support_tickets#update_ticket"
          post "ct_support_tickets/:id/update_ticket", to: "catalyst/api/support_tickets#update_ticket"
          get "/api-docs/v1/swagger.yaml", to: "catalyst/api/api_docs#swagger_v1"
          url = "/ct_api/ct_support_tickets/\#{ticket_id}/sync_comment"
        RUBY
      end

      it "renames names with Cm or CmAdmin as a camel-case segment" do
        expect(rewrite("CmRoleReport\nMyCmRole\nCmAdminReport\n")).to eq("CtRoleReport\nMyCtRole\nCatalystReport\n")
      end

      it "renames the Devise module, the email job and the renamed methods" do
        source = %(devise :database_authenticatable, :cm_admin_authenticatable\nDevise::Strategies::CmAdminAuthenticatable\nSendCmAdminEmailJob.perform_later\n)

        expect(rewrite(source)).to eq(
          %(devise :database_authenticatable, :catalyst_authenticatable\nDevise::Strategies::CatalystAuthenticatable\nCatalyst::SendEmailJob.perform_later\n)
        )
      end

      it "removes host registrations of the gem's Devise strategy and model" do
        source = <<~RUBY
          require "devise"
          require "devise/strategies/cm_admin_authenticatable"
          require "devise/models/catalyst_authenticatable"
          require Rails.root.join("lib/devise/strategies/cm_admin_authenticatable")

          Devise::Models.autoload(:CmAdminAuthenticatable, "devise/models/cm_admin_authenticatable")
          Devise::Models.autoload(:CatalystAuthenticatable, "devise/models/catalyst_authenticatable")

          Devise.setup do |config|
            config.mailer_sender = "x@example.com"
          end

          Devise.add_module(:cm_admin_authenticatable, {
            strategy: true,
            controller: :sessions,
            model: "devise/models/cm_admin_authenticatable",
            route: :session
          })
          Devise.add_module :catalyst_authenticatable, strategy: true

          Warden::Strategies.add(:cm_admin_authenticatable, Devise::Strategies::CmAdminAuthenticatable)
          Warden::Strategies.add(:catalyst_authenticatable, Devise::Strategies::CatalystAuthenticatable) # register auth

          class User < ApplicationRecord
            devise :database_authenticatable, :registerable, :cm_admin_authenticatable
          end
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          require "devise"

          Devise.setup do |config|
            config.mailer_sender = "x@example.com"
          end

          class User < ApplicationRecord
            devise :database_authenticatable, :registerable, :catalyst_authenticatable
          end
        RUBY
      end

      it "keeps unrelated devise requires, modules and warden strategies" do
        source = <<~RUBY
          require "devise/strategies/authenticatable"
          require "devise/models/my_own_strategy"
          Devise.add_module(:my_own_module, strategy: true)
          Warden::Strategies.add(:my_own_module, Devise::Strategies::MyOwnModule)
          Devise::Models.autoload(:MyOwnModule, "devise/models/my_own_module")
        RUBY

        expect(rewrite(source)).to eq(source)
      end

      it "removes include statements for the deleted OtpAuthenticatable concern" do
        source = <<~RUBY
          class User < ApplicationRecord
            include OtpAuthenticatable
            include ::OtpAuthenticatable
            include Trackable

            devise :database_authenticatable, :catalyst_authenticatable
          end

          module Auth
            module User
              extend ActiveSupport::Concern

              included do
                include OtpAuthenticatable
              end
            end
          end
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          class User < ApplicationRecord
            include Trackable

            devise :database_authenticatable, :catalyst_authenticatable
          end

          module Auth
            module User
              extend ActiveSupport::Concern

              included do
              end
            end
          end
        RUBY
      end

      it "keeps an include that mixes OtpAuthenticatable with other modules" do
        source = "class User < ApplicationRecord\n  include OtpAuthenticatable, Trackable\nend\n"

        expect(rewrite(source)).to eq(source)
      end

      it "renames methods renamed in Catalyst 10" do
        source = %(Catalyst.config.cm_admin_models\nCatalyst::Mailer.cm_admin_mail(to: x)\ncm_recognize_path(:show)\napp.deprecators[:cm_admin]\n)

        expect(rewrite(source)).to eq(
          %(Catalyst.config.catalyst_models\nCatalyst::Mailer.send_email(to: x)\ncatalyst_recognize_path(:show)\napp.deprecators[:catalyst]\n)
        )
      end

      it "renames plain names only where Ruby sees a top-level constant" do
        source = <<~RUBY
          ApiToken.where(user:)
          ::Translation.count
          I18n::Backend::ActiveRecord::Translation
          ApiToken::SCOPES
          label = "Translation saved"
          # Translation of the page title
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          Catalyst::ApiToken.where(user:)
          ::Catalyst::Translation.count
          I18n::Backend::ActiveRecord::Translation
          Catalyst::ApiToken::SCOPES
          label = "Translation saved"
          # Translation of the page title
        RUBY
      end

      it "leaves a plain name alone where the file defines it inside another module" do
        source = "module Auth\n  module OtpRequest\n    def x = ::OtpRequest.count\n  end\nend\n"

        expect(rewrite(source)).to eq("module Auth\n  module OtpRequest\n    def x = ::Catalyst::OtpRequest.count\n  end\nend\n")
        expect(rewriter.ambiguous_plain_constants(source)).to eq(["OtpRequest"])
      end

      it "adds class_name to associations named after an engine model" do
        source = <<~RUBY
          belongs_to :cm_role
          has_many :otp_requests, dependent: :destroy # sign-in codes
          has_many :cm_comments, as: :commentable
          has_many :ct_bot_artifacts, through: :ct_bot_messages
          has_many :api_tokens,
            dependent: :destroy
          belongs_to :currency
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          belongs_to :ct_role, class_name: "Catalyst::Role"
          has_many :otp_requests, dependent: :destroy, class_name: "Catalyst::OtpRequest" # sign-in codes
          has_many :ct_comments, as: :commentable, class_name: "Catalyst::Comment"
          has_many :ct_bot_artifacts, through: :ct_bot_messages
          has_many :api_tokens,
            dependent: :destroy
          belongs_to :currency
        RUBY
        expect(rewriter.multiline_associations(source)).to eq([[5, "api_tokens", "Catalyst::ApiToken"]])
      end

      it "renames plain names in class_name strings" do
        expect(rewrite(%(has_many :usages, class_name: "RubyLlmUsage"\nhas_one :token, class_name: '::ApiToken'\n)))
          .to eq(%(has_many :usages, class_name: "Catalyst::RubyLlmUsage"\nhas_one :token, class_name: 'Catalyst::ApiToken'\n))
      end

      it "names the class of factories named after an engine model" do
        source = <<~RUBY
          FactoryBot.define do
            factory :cm_role do
            end
            factory :ct_file_export, parent: :export do
            end
            factory :api_token, class: "ApiToken" do
            end
            factory :blog_post do
            end
          end
          Fabricator(:cm_role) do
          end
        RUBY

        expect(rewrite(source, path: "spec/factories/all.rb")).to eq(<<~RUBY)
          FactoryBot.define do
            factory :ct_role, class: "Catalyst::Role" do
            end
            factory :ct_file_export, parent: :export, class: "Catalyst::FileExport" do
            end
            factory :api_token, class: "Catalyst::ApiToken" do
            end
            factory :blog_post do
            end
          end
          Fabricator(:ct_role, from: "Catalyst::Role") do
          end
        RUBY
      end

      it "qualifies bare top-level constants that the engine now also defines inside Catalyst" do
        source = <<~RUBY
          module CmAdmin
            module CustomHelper
              def user = Current.user
              def comment = ::Comment.first
              def role = CmRole.first
              def other = Foo::Current
            end
          end
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          module Catalyst
            module CustomHelper
              def user = ::Current.user
              def comment = ::Comment.first
              def role = Catalyst::Role.first
              def other = Foo::Current
            end
          end
        RUBY
        expect(rewrite("class Report
  def user = Current.user
end
")).to eq("class Report
  def user = Current.user
end
")
      end

      it "renames engine table, column, association and route names while keeping the mount path" do
        source = <<~RUBY
          scope :admins, -> { joins(:cm_role).where(cm_roles: {name: "Admin"}) }
          def by_role = joins(:cm_role).group("cm_roles.name")
          def raw = execute("SELECT * FROM cm_permissions JOIN cm_roles ON cm_roles.id = cm_role_id")
          def bridge = where(cm_service: 0, cm_bridge_ticket_id: 1, cm_admin_version: "x", cm_admin_installation_id: 2)
          def roles = cm_roles.where(active: true)
          def url = "/cm_admin/cm_roles/1"
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          scope :admins, -> { joins(:ct_role).where(ct_roles: {name: "Admin"}) }
          def by_role = joins(:ct_role).group("ct_roles.name")
          def raw = execute("SELECT * FROM ct_permissions JOIN ct_roles ON ct_roles.id = ct_role_id")
          def bridge = where(ct_service: 0, ct_bridge_ticket_id: 1, catalyst_version: "x", catalyst_installation_id: 2)
          def roles = ct_roles.where(active: true)
          def url = "/cm_admin/ct_roles/1"
        RUBY
        expect(rewriter.bare_table_names(%(truncate("cm_roles")\nlink("/cm_admin/cm_roles")\n))).to eq([[1, "cm_roles"]])
      end

      it "renames a host override of an engine model" do
        expect(rewrite("class ApiToken < ApplicationRecord\nend\n")).to eq("class Catalyst::ApiToken < ApplicationRecord\nend\n")
      end
    end

    describe "the DSL" do
      it "renames the block and the prefixed methods" do
        source = <<~RUBY
          cm_admin do
            cm_index do
              custom_action layout_type: "cm_association_index", action: :cm_index, cm_show: true
            end
            cm_show page_title: :name do
              cm_show_section "Details" do
              end
            end
            cm_new { cm_section "A" do end }
          end
        RUBY

        expect(rewrite(source)).to eq(<<~RUBY)
          catalyst do
            index do
              custom_action layout_type: "ct_association_index", action: :index, ct_show: true
            end
            show page_title: :name do
              show_section "Details" do
              end
            end
            new { section "A" do end }
          end
        RUBY
      end

      it "renames cm_index to index even in files without an admin block" do
        expect(rewrite("def cm_index = 1\ncm_index\n")).to eq("def index = 1\nindex\n")
      end
    end

    describe "paths, layouts and locales" do
      it "moves cm_admin/ paths but keeps URLs" do
        source = %(render partial: "cm_admin/main/table"\nredirect_to "/cm_admin/users"\nlayout "cm_admin"\nrequire "cm_admin/testing/rspec"\nrequire "cm_admin/cm_mcp"\nrequire "catalyst/ct_mcp"\n)

        expect(rewrite(source)).to eq(
          %(render partial: "catalyst/main/table"\nredirect_to "/cm_admin/users"\nlayout "catalyst"\nrequire "catalyst/testing/rspec"\nrequire "catalyst/mcp"\nrequire "catalyst/mcp"\n)
        )
      end

      it "renames the internal helper-method header" do
        expect(rewrite(%(request.headers["X-CM-Helper-Method"]\n), path: "app/javascript/a.js"))
          .to eq(%(request.headers["X-CT-Helper-Method"]\n))
      end

      it "keeps external URLs whose names happen to start with cm" do
        source = %(config.logo = "https://cm-asset-cdn-bucket.s3.ap-south-1.amazonaws.com/cm-badge.png"\n)

        expect(rewrite(source)).to eq(source)
      end

      it "keeps the i18n ActiveRecord storage scope" do
        source = %(I18n::Backend::ActiveRecord.configure do |config|\n  config.scope = "cm_admin"\nend\n)

        expect(rewrite(source)).to eq(source)
      end

      it "moves view paths written with a leading slash, but not URLs" do
        source = %(render "/cm_admin/main/new"\n{render: "/cm_admin/main/history", partial: '/cm_admin/main/table'}\nlink_to "Users", "/cm_admin/users"\n)

        expect(rewrite(source)).to eq(
          %(render "/catalyst/main/new"\n{render: "/catalyst/main/history", partial: '/catalyst/main/table'}\nlink_to "Users", "/cm_admin/users"\n)
        )
      end

      it "rewrites templates and assets" do
        expect(rewrite(%(= render "cm_admin/x"\n= CmRole.count\n), path: "app/views/a.html.slim"))
          .to eq(%(= render "catalyst/x"\n= Catalyst::Role.count\n))
        expect(rewrite(%(import "cm_admin/custom";\n), path: "app/javascript/a.js")).to eq(%(import "catalyst/custom";\n))
        expect(rewrite(%(- x = ::OtpRequest.count + ApiToken.count\np Translation saved\n), path: "app/views/a.html.slim"))
          .to eq(%(- x = ::Catalyst::OtpRequest.count + Catalyst::ApiToken.count\np Translation saved\n))
        expect(rewrite("//= link_tree ../images/cm_admin\n//= link cm_admin/custom.css\n", path: "app/assets/config/manifest.js"))
          .to eq("//= link_tree ../images/catalyst\n//= link catalyst/custom.css\n")
      end

      it "renames the engine's stylesheet, root CSS class, JS config and DOM event" do
        expect(rewrite(%(= stylesheet_link_tag 'cm_admin/cm_admin', media: 'all'\n.cm-admin.auth-wrapper\n.cm-admin-static\n), path: "app/views/layouts/a.html.slim"))
          .to eq(%(= stylesheet_link_tag 'catalyst/application', media: 'all'\n.catalyst.auth-wrapper\n.catalyst-static\n))
        expect(rewrite(".cm-admin .btn, .cm-admin-card { color: red; }\n", path: "app/assets/stylesheets/a.scss"))
          .to eq(".catalyst .btn, .ct-admin-card { color: red; }\n")
        expect(rewrite(%(window.cmAdminConfig.mountPath\ndocument.addEventListener("Catalyst:view-changed", f)\n), path: "app/javascript/a.js"))
          .to eq(%(window.catalystConfig.mountPath\ndocument.addEventListener("catalyst:view-changed", f)\n))
        expect(rewrite("//= link cm_admin/cm_admin.css\n", path: "app/assets/config/manifest.js")).to eq("//= link catalyst/application.css\n")
      end

      it "renames the top-level cm_admin key in locale files" do
        expect(rewrite("en:\n  cm_admin:\n    actions: Actions\n", path: "config/locales/en.yml"))
          .to eq("en:\n  catalyst:\n    actions: Actions\n")
      end
    end
    describe "the route proxy and translation keys" do
      it "renames calls to the engine's route proxy, but not the routes or URLs" do
        source = <<~RUBY
          redirect_to cm_admin.cm_index_user_path, notice: t("cm_admin.users.saved")
          link = cm_admin.root_url if respond_to?(:cm_admin)
          url = "/cm_admin/users"
          token = Rails.application.credentials.dig(:cm_admin, :project_access_key)
          stylesheet_link_tag "cm_admin.css"
        RUBY

        expect(rewrite(source, path: "app/controllers/users_controller.rb")).to eq(<<~RUBY)
          redirect_to catalyst.ct_index_user_path, notice: t("catalyst.users.saved")
          link = catalyst.root_url if respond_to?(:catalyst)
          url = "/cm_admin/users"
          token = Rails.application.credentials.dig(:catalyst, :project_access_key)
          stylesheet_link_tag "catalyst.css"
        RUBY
      end

      it "renames them in templates" do
        expect(rewrite(%(= link_to I18n.t('cm_admin.back'), cm_admin.cm_show_user_path(user)\n), path: "app/views/users/show.html.slim"))
          .to eq(%(= link_to I18n.t('catalyst.back'), catalyst.ct_show_user_path(user)\n))
      end
    end

    describe "the spec helpers" do
      it "renames helpers, hooks, shared examples and metadata in specs" do
        source = <<~RUBY
          require "cm_admin/testing/rspec"

          RSpec.describe "Invoices", type: :request, cm_admin_errors: :allow do
            def cm_admin_record_for(cm_model) = create(:invoice)

            it_behaves_like "cm_admin pages render", skip: ["Invoice#history"]
            include_context "cm_admin full access"

            it "lists invoices" do
              cm_admin_sign_in(role: cm_admin_role("Invoice" => :index))
              expect(cm_admin_index(Invoice)).to list_records(invoice)
              expect(cm_admin_run_bulk(Invoice, :archive, [invoice])).to succeed
              @cm_admin_user_id = 1
            end
          end
        RUBY

        expect(rewrite(source, path: "spec/requests/invoices_spec.rb")).to eq(<<~RUBY)
          require "catalyst/testing/rspec"

          RSpec.describe "Invoices", type: :request, catalyst_errors: :allow do
            def catalyst_record_for(ct_model) = create(:invoice)

            it_behaves_like "catalyst pages render", skip: ["Invoice#history"]
            include_context "catalyst full access"

            it "lists invoices" do
              catalyst_sign_in(role: catalyst_role("Invoice" => :index))
              expect(catalyst_index(Invoice)).to list_records(invoice)
              expect(catalyst_run_bulk(Invoice, :archive, [invoice])).to succeed
              @catalyst_user_id = 1
            end
          end
        RUBY
      end

      it "renames methods with the same names outside specs" do
        source = "def cm_admin_user = User.admins.first\n"

        expect(rewrite(source, path: "app/models/user.rb")).to eq("def catalyst_user = User.admins.first\n")
      end

      it "renames the action notification everywhere" do
        expect(rewrite(%(ActiveSupport::Notifications.subscribe("action.cm_admin") { }\n), path: "config/initializers/audit.rb"))
          .to eq(%(ActiveSupport::Notifications.subscribe("action.catalyst") { }\n))
      end
    end
  end

  describe Catalyst::Upgrade::Runner do
    around do |example|
      Dir.mktmpdir do |dir|
        @root = Pathname(dir)
        example.run
      end
    end

    def write(path, content)
      @root.join(path).dirname.mkpath
      @root.join(path).binwrite(content)
    end

    let(:runner) { described_class.new(root: @root) }

    before do
      write("app/models/concerns/cm_admin/blog_post.rb", "module CmAdmin\n  module BlogPost\n    included do\n      cm_admin do\n      end\n    end\n  end\nend\n")
      write("app/models/blog_post.rb", "class BlogPost < ApplicationRecord\n  include CmAdmin::BlogPost\nend\n")
      write("app/models/api_token.rb", "class ApiToken < ApplicationRecord\n  include CmAdmin::ApiToken\nend\n")
      write("app/models/cm_role.rb", "class CmRole < ApplicationRecord\nend\n")
      write("app/policies/cm_admin/user_policy.rb", "module CmAdmin\n  class UserPolicy < ApplicationPolicy\n  end\nend\n")
      write("app/views/cm_admin/blog_post/preview.html.slim", "p Preview\n")
      write("spec/cm_admin/blog_post_spec.rb", "RSpec.describe BlogPost do\nend\n")
      write("app/assets/images/cm_admin/logo.png", "\x89PNG".b)
      write("config/initializers/cm_admin.rb", "CmAdmin.configure do |config|\n  config.included_models = [BlogPost, CmRole]\nend\n")
      write(".github/workflows/ci.yml", "run: bin/rails cm_admin:verify\n")
      write("app/models/user.rb", "class User < ApplicationRecord\n  has_many :api_tokens,\n    dependent: :destroy\nend\n")
      write("Gemfile", "gem \"cm-admin\"\n")
    end

    it "plans the moves and edits without writing anything" do
      output = StringIO.new
      runner.report(output)

      expect(output.string).to include(
        "dry run",
        "app/models/concerns/cm_admin/blog_post.rb -> app/models/concerns/catalyst/admin/blog_post.rb",
        "spec/cm_admin/blog_post_spec.rb -> spec/catalyst/blog_post_spec.rb",
        "app/models/api_token.rb -> app/models/catalyst/api_token.rb",
        "config/initializers/cm_admin.rb -> config/initializers/catalyst.rb",
        ".github/workflows/ci.yml:1 runs a cm_admin: rake task",
        "app/models/user.rb:2 association :api_tokens continues on the next line",
        "Gemfile:1 still installs cm-admin"
      )
      expect(@root.join("app/models/concerns/cm_admin/blog_post.rb")).to exist
    end

    it "applies the changes, removes the emptied folders and is idempotent" do
      runner.apply!

      expect(@root.join("app/models/concerns/catalyst/admin/blog_post.rb").read)
        .to eq("module Catalyst\n  module Admin::BlogPost\n    included do\n      catalyst do\n      end\n    end\n  end\nend\n")
      expect(@root.join("app/models/blog_post.rb").read).to include("include Catalyst::Admin::BlogPost")
      expect(@root.join("app/models/catalyst/api_token.rb").read)
        .to start_with("class Catalyst::ApiToken < ApplicationRecord\n  self.table_name = \"api_tokens\"\n\n")
      expect(@root.join("app/models/catalyst/role.rb").read)
        .to start_with("class Catalyst::Role < ApplicationRecord\n  self.table_name = \"ct_roles\"\n\n")
      expect(@root.join("app/policies/catalyst/user_policy.rb").read).to start_with("module Catalyst\n")
      expect(@root.join("app/views/catalyst/blog_post/preview.html.slim")).to exist
      expect(@root.join("spec/catalyst/blog_post_spec.rb")).to exist
      expect(@root.join("config/initializers/catalyst.rb").read).to include("Catalyst.configure", "[BlogPost, Catalyst::Role]")
      expect(@root.join("app/assets/images/catalyst/logo.png").binread).to eq("\x89PNG".b)
      expect(Dir.glob("app/**/cm_admin", base: @root)).to be_empty

      expect(described_class.new(root: @root).changes).to be_empty
    end

    it "does not overwrite a file that already exists at the new path" do
      write("app/policies/catalyst/user_policy.rb", "# already moved\n")

      expect(runner.flags.map(&:message)).to include("is not moved: app/policies/catalyst/user_policy.rb already exists")
      runner.apply!
      expect(@root.join("app/policies/catalyst/user_policy.rb").read).to eq("# already moved\n")
      expect(@root.join("app/policies/cm_admin/user_policy.rb")).to exist
    end

    it "removes host copies of the gem's Devise strategy and model, their registrations and the emptied folders" do
      write("lib/devise/strategies/cm_admin_authenticatable.rb", "Warden::Strategies.add(:cm_admin_authenticatable)\n")
      write("lib/devise/models/cm_admin_authenticatable.rb", "module Devise\nend\n")
      write("lib/devise/models/other_strategy.rb", "module Devise\nend\n")
      write("config/initializers/devise.rb", <<~RUBY)
        require "devise/strategies/cm_admin_authenticatable"

        Devise.add_module(:cm_admin_authenticatable, strategy: true)
        Warden::Strategies.add(:cm_admin_authenticatable, Devise::Strategies::CmAdminAuthenticatable)

        Devise.setup do |config|
          config.mailer_sender = "x@example.com"
        end
      RUBY

      output = StringIO.new
      runner.report(output)

      expect(output.string).to include(
        "Remove 2 file(s):",
        "  lib/devise/models/cm_admin_authenticatable.rb",
        "  lib/devise/strategies/cm_admin_authenticatable.rb"
      )

      runner.apply!

      expect(@root.join("lib/devise/strategies")).not_to exist
      expect(@root.join("lib/devise/models/cm_admin_authenticatable.rb")).not_to exist
      expect(@root.join("lib/devise/models/other_strategy.rb")).to exist
      expect(@root.join("config/initializers/devise.rb").read).to eq(<<~RUBY)
        Devise.setup do |config|
          config.mailer_sender = "x@example.com"
        end
      RUBY

      expect(described_class.new(root: @root).deletions).to be_empty
    end

    it "flags references to the host copies that it cannot rewrite" do
      write(".github/workflows/deploy.yml", "run: cat lib/devise/models/cm_admin_authenticatable.rb\n")

      expect(runner.flags.map(&:message)).to include(
        a_string_matching(/host copy of the gem's Devise strategy or model/)
      )
    end

    it "upgrades a copy of the feature app into code that still parses" do
      @root.children.each(&:rmtree)
      FileUtils.cp_r(%w[app config lib db].map { |dir| Rails.root.join(dir) }, @root)
      FileUtils.rm_rf(@root.join("app/assets/builds"))

      described_class.new(root: @root).apply!

      ruby_files = Dir.glob("**/*.rb", base: @root)
      expect(ruby_files.reject { |path| Prism.parse_success?(@root.join(path).read) }).to be_empty
      expect(Dir.glob("app/**/cm_admin", base: @root)).to be_empty
      expect(`grep -rlw CmAdmin #{@root.join("app")} #{@root.join("config")} --include=*.rb`.split).to be_empty
      expect(described_class.new(root: @root).changes).to be_empty
    end
  end

  describe "the rake task" do
    before do
      Rails.application.load_tasks unless Rake::Task.task_defined?("catalyst:upgrade")
      allow(Rails).to receive(:root).and_return(@root)
    end

    around do |example|
      Dir.mktmpdir do |dir|
        @root = Pathname(dir)
        @root.join("config/initializers").mkpath
        @root.join("config/initializers/cm_admin.rb").write("CmAdmin.configure { |config| config }\n")
        example.run
      end
    end

    def run_task(env)
      env.each { |key, value| ENV[key] = value }
      Rake::Task["catalyst:upgrade"].reenable
      Rake::Task["catalyst:upgrade"].invoke
    ensure
      env.each_key { |key| ENV.delete(key) }
    end

    it "prints a dry run by default" do
      expect { run_task({}) }.to output(/dry run.*config\/initializers\/cm_admin\.rb -> config\/initializers\/catalyst\.rb/m).to_stdout
      expect(@root.join("config/initializers/cm_admin.rb")).to exist
    end

    it "refuses to apply with uncommitted changes" do
      system("git", "-C", @root.to_s, "init", "-q", exception: true)

      expect { run_task("APPLY" => "1") }.to raise_error(SystemExit).and output(/Commit or stash/).to_stderr
      expect(@root.join("config/initializers/cm_admin.rb")).to exist
    end
  end
end

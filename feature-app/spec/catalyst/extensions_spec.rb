require "rails_helper"

RSpec.describe Catalyst::Extension do
  let(:user_model) { Catalyst::Model.find_by(name: "User") }
  let(:blog_model) { Catalyst::Model.find_by(name: "BlogPost") }

  after { Catalyst::Current.reset }

  def build_extension(**attributes)
    described_class.new({kind: "custom_action", target_model: "User", key: "edit_name", label: "Edit name",
                         settings: {fields: %w[first_name last_name]}}.merge(attributes))
  end

  describe "validation" do
    it "accepts a form made of edit-form fields" do
      expect(build_extension).to be_valid
    end

    it "rejects fields that are not on the edit form" do
      extension = build_extension(settings: {fields: %w[encrypted_password]})

      expect(extension).not_to be_valid
      expect(extension.errors[:settings].join).to include("not on the User edit form")
    end

    it "rejects fields matched by filter_parameters even when they are on the edit form" do
      allow(Rails.application.config).to receive(:filter_parameters).and_return([:last_name])

      expect(build_extension).not_to be_valid
    end

    it "rejects a key used by a code-defined action" do
      extension = build_extension(key: "edit")

      expect(extension).not_to be_valid
      expect(extension.errors[:key]).to include("is already used by an action on User")
    end

    it "rejects a key whose ext_ name matches a code-defined action" do
      defined = user_model.defined_actions +
        [Catalyst::Models::Action.new(name: "ext_sync", verb: :patch, path: ":id/ext_sync")]
      allow(user_model).to receive(:defined_actions).and_return(defined)
      extension = build_extension(key: "sync")

      expect(extension).not_to be_valid
      expect(extension.errors[:key]).to include("is already used by an action on User")
    end

    it "rejects unknown kinds and models" do
      expect(build_extension(kind: "script")).not_to be_valid
      expect(build_extension(target_model: "Kernel")).not_to be_valid
    end

    it "rejects set_values with values that are not plain or not valid enum keys" do
      expect(build_extension(settings: {mode: "set_values", values: {last_name: {nested: true}}})).not_to be_valid
      expect(build_extension(target_model: "BlogPost", key: "x1", kind: "bulk_action", settings: {values: {status: "bogus"}})).not_to be_valid
    end

    it "validates dashboard widgets against the model's columns, index filters and associations" do
      valid = {widgets: [{type: "metric", title: "Posts"}, {type: "chart", title: "By status", group_by: "status", chart_type: "pie"},
        {type: "chart", title: "Monthly", group_by: "created_at", period: "month"}], filters: %w[search status]}
      expect(build_extension(kind: "dashboard", target_model: "BlogPost", key: "insights", settings: valid)).to be_valid

      [
        {widgets: [{type: "metric", title: "Sum", aggregate: "sum", column: "title"}]},
        {widgets: [{type: "chart", title: "Bad", group_by: "1; DROP TABLE users"}]},
        {widgets: [{type: "chart", title: "Bad", group_by: "status", chart_type: "custom"}]},
        {widgets: [{type: "metric", title: "Bad", association: "versions"}]},
        {widgets: [{type: "metric", title: "Posts"}], filters: %w[archived_at]}
      ].each do |settings|
        expect(build_extension(kind: "dashboard", target_model: "BlogPost", key: "insights", settings:)).not_to be_valid, settings.inspect
      end
    end
  end

  describe "status" do
    let(:extension_model) { Catalyst::Model.find_by(name: "Catalyst::Extension") }

    it "has a badge class for every status" do
      expect(described_class::STATUS_BADGE_CLASS.keys.map(&:to_s)).to match_array(described_class.statuses.keys)
    end

    it "offers Activate only on disabled extensions and Disable only on active ones" do
      extension = build_extension.tap(&:save!)
      activate, disable = %w[activate disable].map { |name| extension_model.find_action(name) }

      expect([activate.display_if.call(extension), disable.display_if.call(extension)]).to eq([false, true])
      extension.disabled!
      expect([activate.display_if.call(extension), disable.display_if.call(extension)]).to eq([true, false])
    end

    it "runs the actions as status changes" do
      extension = build_extension.tap(&:save!)
      allow(extension_model).to receive(:params).and_return(ActionController::Parameters.new(id: extension.id))

      extension_model.find_action("disable").code_block.call(nil)
      expect(extension.reload).to be_disabled
      extension_model.find_action("activate").code_block.call(nil)
      expect(extension.reload).to be_active
    end
  end

  describe "request overlay" do
    before { build_extension.save! }

    it "is invisible until extensions are activated for the request" do
      expect(user_model.available_actions.map(&:name)).not_to include("ext_edit_name")

      Catalyst::Extensions.activate!

      action = user_model.available_actions.find { |candidate| candidate.name == "ext_edit_name" }
      expect(action).to have_attributes(action_type: :custom, display_type: :form_modal, path: ":id/ext/edit_name", permission_name: "edit")
      expect(user_model.available_fields["ext_edit_name"].first.section_fields.map { |item| item[:object].field_name.to_s })
        .to eq(%w[first_name last_name])
    end

    it "leaves out disabled extensions until they are active again" do
      described_class.find_by(key: "edit_name").disabled!
      Catalyst::Extensions.activate!

      expect(user_model.available_actions.map(&:name)).not_to include("ext_edit_name")
    end

    it "rejects an unknown status" do
      expect(build_extension(status: "archived")).not_to be_valid
    end

    it "never adds extensions to the code-defined action list" do
      Catalyst::Extensions.activate!
      user_model.available_actions

      expect(user_model.defined_actions.map(&:name)).not_to include("ext_edit_name")
    end

    it "drops an extension whose field left the edit form instead of exposing it" do
      allow(Catalyst::Extensions::FieldAllowlist).to receive(:form_fields).and_return({})
      Catalyst::Extensions.activate!

      expect(user_model.available_actions.map(&:name)).not_to include("ext_edit_name")
    end

    it "builds dashboard and bulk actions" do
      described_class.create!(kind: "bulk_action", target_model: "BlogPost", key: "feature", label: "Feature", settings: {values: {is_featured: true}})
      described_class.create!(kind: "dashboard", target_model: "BlogPost", key: "insights", label: "Insights",
        settings: {widgets: [{type: "metric", title: "Posts"}]})
      Catalyst::Extensions.activate!

      kinds = blog_model.available_actions.select(&:extension_key).to_h { |action| [action.name, [action.action_type, action.permission_name]] }
      expect(kinds).to eq("ext_feature" => [:bulk_action, "edit"], "ext_insights" => [:dashboard, "index"])
      # The index lists collection-route actions as custom actions, so these must not be collection routes or they
      # would show twice: once in their own place (dashboard link, bulk bar) and once as a custom action.
      expect(blog_model.available_actions.select(&:extension_key).map(&:route_type)).to all(be_nil)
    end
  end

  describe "authorization" do
    before do
      build_extension.save!
      Catalyst::Extensions.activate!
    end

    it "maps an extension action to its kind's permission" do
      expect(Catalyst::Extensions.permission_action_name("User", "ext_edit_name")).to eq("edit")
      expect(Catalyst::Extensions.permission_action_name("User", "show")).to eq("show")
    end

    it "denies an extension name with no stored row" do
      expect(Catalyst::Extensions.permission_action_name("User", "ext_missing")).to be_nil
      expect(Catalyst::Authorization.allowed?("User", User, "ext_missing")).to be(false)
      expect { Catalyst::Authorization.authorize!("User", User, "ext_missing") }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "treats a code-defined ext_ action as a code action, not an extension lookup" do
      defined = user_model.defined_actions +
        [Catalyst::Models::Action.new(name: "ext_sync", verb: :patch, path: ":id/ext_sync")]
      allow(user_model).to receive(:defined_actions).and_return(defined)

      expect(Catalyst::Extensions.permission_action_name("User", "ext_sync")).to eq("ext_sync")
      expect(Catalyst::Extensions.path_for("ext_sync", user_model)).to be_nil
    end
  end

  describe "deleting" do
    let!(:extension) { build_extension.tap(&:save!) }

    def sign_in_with(*user_permissions)
      role = FactoryBot.create(:ct_role)
      user_permissions.each do |model_name, action_name|
        Catalyst::Permission.create!(ct_role: role, ar_model_name: model_name, action_name:, scope_name: "all")
      end
      Current.user = FactoryBot.create(:user, ct_role: role)
      Rails.cache.clear
      Catalyst::Authorization.load_permissions(Current.user)
    end

    after { Current.user = nil }

    it "is refused without the kind's permission on the target model, leaving the row in place" do
      sign_in_with(["Catalyst::Extension", "destroy"])

      expect(extension.destroy).to be(false)
      expect(extension.errors.full_messages).to eq(["You need the edit permission on User to delete this extension"])
      expect(described_class.exists?(extension.id)).to be(true)
    end

    it "is allowed with the kind's permission on the target model" do
      sign_in_with(["Catalyst::Extension", "destroy"], ["User", "edit"])

      expect(extension.destroy).to be_truthy
    end

    it "is allowed without a signed-in user, for consoles and jobs" do
      expect(extension.destroy).to be_truthy
    end
  end

  describe "changing status" do
    let!(:extension) { build_extension.tap(&:save!) }

    def sign_in_with(*user_permissions)
      role = FactoryBot.create(:ct_role)
      user_permissions.each do |model_name, action_name|
        Catalyst::Permission.create!(ct_role: role, ar_model_name: model_name, action_name:, scope_name: "all")
      end
      Current.user = FactoryBot.create(:user, ct_role: role)
      Rails.cache.clear
      Catalyst::Authorization.load_permissions(Current.user)
    end

    after { Current.user = nil }

    it "is refused without the kind's permission on the target model, leaving the status unchanged" do
      sign_in_with(["Catalyst::Extension", "disable"])

      expect(extension.update(status: :disabled)).to be(false)
      expect(extension.errors.full_messages).to eq(["You need the edit permission on User to change this extension"])
      expect(extension.reload).to be_active
    end

    it "is allowed with the kind's permission on the target model" do
      sign_in_with(["Catalyst::Extension", "disable"], ["User", "edit"])

      expect(extension.update(status: :disabled)).to be(true)
    end

    it "does not block updates that leave the status unchanged" do
      sign_in_with(["Catalyst::Extension", "index"])

      expect(extension.update(label: "Renamed")).to be(true)
    end
  end

  describe "paths" do
    it "builds member and collection paths on the generic extension routes" do
      expect(Catalyst::Extensions.path_for("ext_edit_name", "User", 5)).to eq("#{Catalyst::Engine.mount_path}/users/5/ext/edit_name")
      expect(Catalyst::RouteHelper.ct_path("ext_insights", BlogPost)).to eq("#{Catalyst::Engine.mount_path}/blog_posts/ext/insights")
    end
  end

  describe "cmaibot tools" do
    let(:role) { FactoryBot.create(:ct_role, :with_full_permissions) }
    let(:user) { FactoryBot.create(:user, ct_role: role) }
    let(:create_args) { {kind: "custom_action", target_model: "User", key: "edit_email", label: "Edit email", settings: {fields: %w[email]}} }

    before { Current.user = user }

    after { Current.user = nil }

    def grant(*action_names)
      action_names.each do |action_name|
        Catalyst::Permission.find_or_create_by!(ct_role: role, ar_model_name: "Catalyst::Extension", action_name:, scope_name: "all")
      end
      Rails.cache.clear
    end

    def tool(name) = Catalyst::Mcp::Server.tools_for(user).find { |candidate| candidate.tool_name == name }

    def payload(response) = JSON.parse(response.content.first[:text])

    it "uses only generic model tools, plus extension_options for what a model allows" do
      grant("index", "show", "new", "create", "destroy", "activate", "disable")

      expect(Catalyst::Mcp::Server.tools_for(user).map(&:tool_name).grep(/extension/)).to match_array(
        %w[extension_list extension_get extension_create extension_destroy extension_activate extension_disable extension_options]
      )
    end

    it "offers extension_options and extension_create only with the New permission" do
      grant("index")
      expect(tool("extension_options")).to be_nil
      expect(tool("extension_create")).to be_nil
    end

    context "with the New permission" do
      before { grant("index", "new", "create", "destroy") }

      it "describes the options and creates extensions with object settings" do
        options = payload(tool("extension_options").call(target_model: "User"))
        expect(options["edit_form_fields"]).to include("first_name", "email")
        expect(tool("extension_create").input_schema.to_h.dig(:properties, :settings, :type)).to include("object")

        created = payload(tool("extension_create").call(**create_args))

        expect(created).to include("key" => "edit_email", "target_model" => "User")
        expect(described_class.find_by(key: "edit_email")).to have_attributes(settings: {"fields" => ["email"]}, position: 1)
      end

      it "returns the allowlist message the bot can act on" do
        response = payload(tool("extension_create").call(**create_args.merge(settings: {fields: %w[encrypted_password]})))

        expect(response["error"]).to eq("Validation failed")
        expect(response["message"]).to include("allowed: first_name")
      end

      it "refuses models where the user lacks the kind's permission" do
        Catalyst::Permission.where(ct_role: role, ar_model_name: "BlogPost", action_name: "edit").delete_all
        Rails.cache.clear

        response = payload(tool("extension_create").call(kind: "bulk_action", target_model: "BlogPost", key: "feature", label: "Feature",
          settings: {values: {is_featured: true}}))

        expect(response["message"]).to include("You need the edit permission on BlogPost to add this extension")
        expect(described_class.count).to eq(0)
      end

      it "returns the model's reason when the generic destroy is refused" do
        created = payload(tool("extension_create").call(**create_args))
        Catalyst::Permission.where(ct_role: role, ar_model_name: "User", action_name: "edit").delete_all
        Rails.cache.clear

        response = payload(tool("extension_destroy").call(id: created["id"].to_s))

        expect(response).to eq("error" => "Not deleted", "message" => "You need the edit permission on User to delete this extension")
        expect(described_class.count).to eq(1)
      end
    end
  end

  describe "settings from forms" do
    it "parses JSON text and reports invalid JSON" do
      expect(build_extension(settings: '{"fields": ["first_name"]}')).to be_valid

      extension = build_extension(settings: "{not json")
      expect(extension).not_to be_valid
      expect(extension.errors[:settings].first).to start_with("is not valid JSON")
      expect(build_extension(settings: "[1, 2]").tap(&:valid?).errors[:settings]).to include("must be a JSON object")
    end
  end

  describe "Roles screen" do
    it "does not list extension actions as permissions" do
      build_extension.save!
      Catalyst::Extensions.activate!

      expect(user_model.available_actions.select(&:display_on_permission_page?).map(&:name)).not_to include("ext_edit_name")
    end
  end
end

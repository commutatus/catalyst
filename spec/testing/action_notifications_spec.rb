require "rails_helper"

RSpec.describe "action.catalyst notifications", type: :request do
  let(:user) { catalyst_sign_in }
  let!(:draft_form) { FactoryBot.create(:demo_form, status: :draft, user:) }
  let!(:rejected_form) { FactoryBot.create(:demo_form, status: :rejected, user:) }
  let(:events) { [] }

  around do |example|
    subscriber = ActiveSupport::Notifications.subscribe(Catalyst::ACTION_NOTIFICATION) { |*, payload| events << payload }
    example.run
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  it "is named action.catalyst" do
    expect(Catalyst::ACTION_NOTIFICATION).to eq("action.catalyst")
  end

  describe "custom actions" do
    it "reports the record a successful action returned" do
      patch catalyst_path(DemoForm, :approve, draft_form)

      expect(events).to eq([{model: "DemoForm", action: "approve", action_type: "custom",
                             succeeded_ids: [draft_form.id], failed_ids: [], errors: []}])
    end

    it "reports the message of an exception the action rescued" do
      post catalyst_path(DemoForm, :quick_edit, draft_form), params: {demo_form: {name: "Renamed", status: "bogus"}}

      # Rails 8.2 appends the valid values to ActiveRecord enum error messages.
      expect(events).to match([{model: "DemoForm", action: "quick_edit", action_type: "custom", succeeded_ids: [],
                                failed_ids: [draft_form.id],
                                errors: [{ids: [draft_form.id], message: a_string_starting_with("'bogus' is not a valid status"),
                                          exception: an_instance_of(ArgumentError)}]}])
    end

    it "reports the validation errors of the record the action returned" do
      blog_post = FactoryBot.create(:blog_post)

      post catalyst_path(BlogPost, :retitle_update, blog_post), params: {blog_post: {title: ""}}

      expect(events).to eq([{model: "BlogPost", action: "retitle_update", action_type: "custom", succeeded_ids: [],
                             failed_ids: [blog_post.id], errors: [{ids: [blog_post.id], message: "Title can't be blank"}]}])
    end

    describe "a collection action" do
      let(:export_all) { Catalyst::Model.find_by(name: "DemoForm").find_action(:export_all) }

      it "succeeds when it returns a collection, and goes back to the page it came from" do
        get catalyst_path(DemoForm, :export_all), headers: {"Referer" => "/catalyst/demo_forms?page=2"}

        expect(events).to eq([{model: "DemoForm", action: "export_all", action_type: "custom", succeeded_ids: [], failed_ids: [], errors: []}])
        expect(response).to redirect_to("/catalyst/demo_forms?page=2")
        expect(flash[:success]).to include("Export All was successful")
      end

      it "goes to the index when it came from nowhere" do
        get catalyst_path(DemoForm, :export_all)

        expect(response).to redirect_to("/catalyst/demo_forms")
      end

      it "follows its own redirect_to" do
        allow(export_all).to receive(:redirect_to).and_return(->(_records) { "archive" })
        get catalyst_path(DemoForm, :export_all)

        expect(response).to redirect_to("/catalyst/demo_forms/archive")
      end

      it "reports a failure without record ids" do
        allow(export_all).to receive(:code_block).and_return(->(_records) { raise "export failed" })
        get catalyst_path(DemoForm, :export_all)

        expect(events.sole).to include(succeeded_ids: [], failed_ids: [],
          errors: [{ids: [], message: "export failed", exception: an_instance_of(RuntimeError)}])
      end
    end

    it "does not report pages, tabs or denied requests" do
      get catalyst_path(DemoForm, :detailed_view_page, draft_form)
      get catalyst_path(DemoForm, :constant_maps, draft_form)
      catalyst_sign_in(role: catalyst_role)
      patch catalyst_path(DemoForm, :approve, draft_form)

      expect(events).to be_empty
      expect(draft_form.reload).to be_draft
    end

    it "leaves the response as it was" do
      patch catalyst_path(DemoForm, :approve, draft_form), headers: {"Referer" => "/catalyst/demo_forms"}

      expect(response).to redirect_to("/catalyst/demo_forms#row-#{draft_form.id}")
      expect(flash[:success]).to include("Approve was successful")
    end
  end

  describe "bulk actions" do
    def run_bulk(action, records, **params)
      post catalyst_path(DemoForm, action), params: {selected_ids: records.map(&:id).join(","), **params},
        headers: {"Referer" => "/catalyst/demo_forms"}
    end

    it "reports each record that succeeded and each that failed, with its message" do
      run_bulk(:bulk_status_update, [draft_form, rejected_form], demo_form: {status: "published"})

      expect(events).to match([{
        model: "DemoForm", action: "bulk_status_update", action_type: "bulk_action",
        succeeded_ids: [draft_form.id], failed_ids: [rejected_form.id],
        errors: [{ids: [rejected_form.id], message: "Validation failed: Status can publish only from draft status",
                  exception: an_instance_of(ActiveRecord::RecordInvalid)}]
      }])
    end

    it "reports every selected record when all succeed" do
      run_bulk(:bulk_status_update, [draft_form, rejected_form], demo_form: {status: "archived"})

      expect(events.sole).to include(succeeded_ids: [draft_form.id, rejected_form.id], failed_ids: [], errors: [])
    end

    it "reports one error for all records when a bulk-mode action fails" do
      allow(DemoForm).to receive(:where).and_call_original
      action = Catalyst::Model.find_by(name: "DemoForm").find_action(:bulk_approve)
      allow(action).to receive_messages(execution_mode: :bulk, code_block: ->(_ids) { raise "batch exploded" })

      run_bulk(:bulk_approve, [draft_form, rejected_form])

      expect(events.sole).to include(
        succeeded_ids: [], failed_ids: [draft_form.id, rejected_form.id],
        errors: [{ids: [draft_form.id, rejected_form.id], message: "batch exploded", exception: an_instance_of(RuntimeError)}]
      )
    end

    it "leaves the response as it was" do
      run_bulk(:bulk_status_update, [draft_form, rejected_form], demo_form: {status: "published"})

      expect(response).to redirect_to("/catalyst/demo_forms?selected_ids=#{rejected_form.id}")
      expect(flash.keys).to include("custom_action_success", "custom_action_error")
    end
  end
end

RSpec.describe Catalyst::Model do
  let(:ct_model) { described_class.find_by(name: "DemoForm") }

  describe "#find_action" do
    it "finds a declared action by name" do
      expect(ct_model.find_action(:approve)).to have_attributes(name: "approve", display_type: :modal)
      expect(ct_model.find_action("index").name).to eq("index")
    end

    it "returns nil for an undeclared action" do
      expect(ct_model.find_action(:publish)).to be_nil
    end
  end

  describe "#find_filter" do
    it "finds an index filter by its column" do
      expect(ct_model.find_filter(:status)).to have_attributes(db_column_name: :status, filter_type: :multi_select)
    end

    it "finds the search filter by its type" do
      expect(ct_model.find_filter(:search).filter_type).to eq(:search)
    end

    it "looks in the given action" do
      expect(described_class.find_by(name: "User").find_filter(:ct_role_id, action: :dashboard_user).filter_type).to eq(:single_select)
    end

    it "returns nil for an undeclared filter or action" do
      expect(ct_model.find_filter(:state)).to be_nil
      expect(ct_model.find_filter(:status, action: :nowhere)).to be_nil
    end
  end
end

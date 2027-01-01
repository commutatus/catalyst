require "rails_helper"

RSpec.describe "Catalyst action helpers", type: :request do
  let(:user) { catalyst_sign_in }
  let!(:draft_form) { FactoryBot.create(:demo_form, name: "Draft Form", status: :draft, user:) }
  let!(:rejected_form) { FactoryBot.create(:demo_form, name: "Rejected Form", status: :rejected, user:) }
  let(:blog_post) { FactoryBot.create(:blog_post, title: "Original title") }

  def failure_message
    yield
    raise "expected the expectation to fail"
  rescue RSpec::Expectations::ExpectationNotMetError => e
    e.message
  end

  describe "catalyst_run" do
    it "derives the verb and path of a modal action" do
      result = catalyst_run(draft_form, :approve)

      expect(request.method).to eq("PATCH")
      expect(request.path).to eq("/catalyst/demo_forms/#{draft_form.id}/approve")
      expect(result).to succeed
      expect(draft_form.reload).to be_published
    end

    it "sends the record's show page as the Referer, where the engine redirects back to" do
      catalyst_run(draft_form, :approve)

      expect(response).to redirect_to("/catalyst/demo_forms/#{draft_form.id}#row-#{draft_form.id}")
    end

    it "nests the params of a form_modal action under the model's param key" do
      result = catalyst_run(draft_form, :quick_edit, params: {name: "Edited", status: "rejected"})

      expect(request.request_parameters).to eq("demo_form" => {"name" => "Edited", "status" => "rejected"})
      expect(result).to succeed
      expect(draft_form.reload).to have_attributes(name: "Edited", status: "rejected")
    end

    it "submits a form_page action to its generated update action" do
      result = catalyst_run(blog_post, :retitle, params: {title: "New title"})

      expect(request.method).to eq("POST")
      expect(request.path).to eq("/catalyst/blog_posts/#{blog_post.id}/retitle")
      expect(result).to succeed
      expect(blog_post.reload.title).to eq("New title")
    end

    it "reports a validation failure of a form_page action, which the response shows as a re-rendered form" do
      result = catalyst_run(blog_post, :retitle, params: {title: ""})

      expect(response).to have_http_status(:unprocessable_entity)
      expect(result).to fail_with("Title can't be blank")
      expect(blog_post.reload.title).to eq("Original title")
    end

    it "is denied an action display_if hides" do
      expect(rejected_form).not_to offer_action(:approve)

      expect(catalyst_run(rejected_form, :approve).outcome).to eq("it was denied to the signed-in user")
      expect(rejected_form.reload).to be_rejected
    end

    it "does not run for a user without the permission" do
      catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show]))

      result = catalyst_run(draft_form, :approve)

      expect(result).not_to succeed
      expect(result.outcome).to eq("it was denied to the signed-in user")
      expect(draft_form.reload).to be_draft
    end

    describe "strictness" do
      it "raises on an undeclared action" do
        expect { catalyst_run(draft_form, :publish) }.to raise_error(ArgumentError, /DemoForm has no catalyst action :publish\. Declared: /)
      end

      it "raises on a param that is not a form field of the action" do
        expect { catalyst_run(draft_form, :quick_edit, params: {age: 3}) }.to raise_error(
          ArgumentError, "DemoForm has no catalyst form field on :quick_edit :age. Declared: :description, :name, :status"
        )
      end

      it "raises on params for an action without a form" do
        expect { catalyst_run(draft_form, :approve, params: {note: "x"}) }.to raise_error(
          ArgumentError, "DemoForm action :approve has no form, so it takes no params"
        )
      end

      it "points to catalyst_run_bulk for a bulk action" do
        expect { catalyst_run(draft_form, :bulk_approve) }.to raise_error(
          ArgumentError, "DemoForm action :bulk_approve is a bulk action: use catalyst_run_bulk(DemoForm, :bulk_approve, records)"
        )
      end

      it "raises on a default action" do
        expect { catalyst_run(draft_form, :destroy) }.to raise_error(ArgumentError, "DemoForm action :destroy is not a custom action")
      end

      it "raises on a page action, which has nothing to run" do
        expect { catalyst_run(draft_form, :detailed_view_page) }.to raise_error(ArgumentError, /opens a page and has nothing to run/)
      end

      it "raises when a member action gets a model instead of a record" do
        expect { catalyst_run(DemoForm, :approve) }.to raise_error(ArgumentError, "DemoForm action :approve is a member action: pass a record")
      end
    end
  end

  describe "catalyst_run_bulk" do
    it "posts the selected ids and the nested form params" do
      result = catalyst_run_bulk(DemoForm, :bulk_status_update, [draft_form, rejected_form], params: {status: "archived"})

      expect(request.method).to eq("POST")
      expect(request.path).to eq("/catalyst/demo_forms/bulk_status_update")
      expect(request.request_parameters).to eq(
        "demo_form" => {"status" => "archived"}, "selected_ids" => "#{draft_form.id},#{rejected_form.id}"
      )
      expect(result).to succeed
      expect([draft_form.reload, rejected_form.reload]).to all(be_archived)
    end

    it "reports which records failed and why" do
      result = catalyst_run_bulk(DemoForm, :bulk_status_update, [draft_form, rejected_form], params: {status: "published"})

      expect(result).not_to succeed
      expect(result).to fail_for(rejected_form).with_message("can publish only from draft status")
      expect(result).not_to fail_for(draft_form)
      expect(result.succeeded_ids).to eq([draft_form.id])
    end

    it "raises on a custom action" do
      expect { catalyst_run_bulk(DemoForm, :approve, [draft_form]) }.to raise_error(
        ArgumentError, "DemoForm action :approve is not a bulk action: use catalyst_run(record, :approve)"
      )
    end

    it "raises on a param that is not a form field of the action" do
      expect { catalyst_run_bulk(DemoForm, :bulk_status_update, [draft_form], params: {name: "x"}) }.to raise_error(
        ArgumentError, "DemoForm has no catalyst form field on :bulk_status_update :name. Declared: :status"
      )
    end
  end

  describe "catalyst_open" do
    it "returns a modal's content without submitting it" do
      modal = catalyst_open(draft_form, :approve)

      expect(modal.title).to eq("Approve Demo Form")
      expect(modal.text).to include("Are you sure you want to approve this demo form?")
      expect(draft_form.reload).to be_draft
    end

    it "lists the fields of a form_modal" do
      modal = catalyst_open(draft_form, :quick_edit)

      expect(modal.field_names).to eq(%w[name status description])
      expect(modal.to_s).to include("Quickly edit form details")
    end

    it "opens a form_page" do
      modal = catalyst_open(blog_post, :retitle)

      expect(modal.title).to eq("Retitle Blog Post")
      expect(modal.field_names).to eq(%w[title])
    end

    it "raises on an undeclared action" do
      expect { catalyst_open(draft_form, :publish) }.to raise_error(ArgumentError, /DemoForm has no catalyst action :publish/)
    end
  end

  describe "succeed" do
    it "fails with the error messages of a failed action" do
      message = failure_message { expect(catalyst_run(draft_form, :quick_edit, params: {status: "bogus"})).to succeed }

      # Rails versions quote the value differently and may append the valid values.
      expect(message).to match(/\Aexpected DemoForm action :quick_edit to succeed, but it failed with "\\?["']bogus\\?["'] is not a valid status/)
    end

    it "fails when the action did not run" do
      catalyst_sign_in(role: catalyst_role)

      message = failure_message { expect(catalyst_run(draft_form, :approve)).to succeed }

      expect(message).to eq("expected DemoForm action :approve to succeed, but it was denied to the signed-in user")
    end

    it "fails negated when the action succeeded" do
      message = failure_message { expect(catalyst_run(draft_form, :approve)).not_to succeed }

      expect(message).to eq("expected DemoForm action :approve not to succeed, but it did")
    end
  end

  describe "fail_with" do
    let(:result) { catalyst_run(draft_form, :quick_edit, params: {status: "bogus"}) }

    it "matches part of a message or a pattern" do
      expect(result).to fail_with("not a valid status")
      expect(result).to fail_with(/bogus.*valid/)
    end

    it "fails with the actual messages" do
      message = failure_message { expect(result).to fail_with("Name can't be blank") }

      expect(message).to match(
        /\Aexpected DemoForm action :quick_edit to fail with "Name can't be blank", but it failed with "\\?["']bogus\\?["'] is not a valid status/
      )
    end

    it "fails when the action succeeded" do
      message = failure_message { expect(catalyst_run(draft_form, :approve)).to fail_with("anything") }

      expect(message).to eq(%(expected DemoForm action :approve to fail with "anything", but it succeeded))
    end
  end

  describe "fail_for" do
    let(:result) { catalyst_run_bulk(DemoForm, :bulk_status_update, [draft_form, rejected_form], params: {status: "published"}) }

    it "fails when the record did not fail" do
      message = failure_message { expect(result).to fail_for(draft_form) }

      expect(message).to start_with("expected DemoForm action :bulk_status_update to fail for record #{draft_form.id}, but it failed with")
    end

    it "fails with the record's actual message" do
      message = failure_message { expect(result).to fail_for(rejected_form).with_message("Name can't be blank") }

      expect(message).to eq(
        %(expected DemoForm action :bulk_status_update to fail for record #{rejected_form.id} with "Name can't be blank", ) +
        %(but it failed for that record with "Validation failed: Status can publish only from draft status")
      )
    end
  end

  describe "offer_action" do
    it "follows display_if" do
      expect(draft_form).to offer_action(:approve)
      expect(rejected_form).not_to offer_action(:approve)
    end

    it "covers edit, destroy, buttons, modals and pages" do
      expect(draft_form).to offer_action(:edit).and offer_action(:destroy).and offer_action(:styled_action)
        .and offer_action(:quick_edit).and offer_action(:detailed_view_page)
    end

    it "follows the permissions of the user given in to" do
      viewer = FactoryBot.create(:user, ct_role: catalyst_role(DemoForm => %i[index show approve]))

      expect(draft_form).to offer_action(:approve).to(viewer)
      expect(draft_form).not_to offer_action(:edit).to(viewer)
    end

    it "offers nothing for a record outside the user's policy scope" do
      leave_request = FactoryBot.create(:leave_request)
      outsider = FactoryBot.create(:user, ct_role: catalyst_role(LeaveRequest => %i[index show edit].index_with(:user_only)))

      expect(leave_request).to offer_action(:edit)
      expect(leave_request).not_to offer_action(:edit).to(outsider)
    end

    it "keeps checking as the same user after a record that was not found" do
      leave_request = FactoryBot.create(:leave_request)
      employee = FactoryBot.create(:user, ct_role: catalyst_role(LeaveRequest => %i[index show edit].index_with(:user_only)))
      own_request = FactoryBot.create(:leave_request, user: employee, start_date: leave_request.start_date + 3.weeks,
        end_date: leave_request.end_date + 3.weeks)

      expect(leave_request).not_to offer_action(:edit).to(employee)
      expect(own_request).to offer_action(:edit)
    end

    it "fails with the actions that are offered" do
      message = failure_message { expect(rejected_form).to offer_action(:approve) }

      expect(message).to match(/\Aexpected DemoForm #{rejected_form.id} to offer action :approve, but it offers :edit, :destroy, /)
    end

    it "fails negated" do
      message = failure_message { expect(draft_form).not_to offer_action(:approve) }

      expect(message).to eq("expected DemoForm #{draft_form.id} not to offer action :approve, but it does")
    end

    it "raises on an undeclared action" do
      expect { expect(draft_form).to offer_action(:publish) }.to raise_error(ArgumentError, /DemoForm has no catalyst action :publish/)
    end

    it "raises on an action it cannot see on a record" do
      expect { expect(draft_form).to offer_action(:bulk_approve) }.to raise_error(
        ArgumentError, "offer_action covers edit, destroy and member custom actions; DemoForm action :bulk_approve is none of those"
      )
    end
  end
end

require "rails_helper"
require "cm_admin/testing/rspec"

# What submitting the DemoForm form saves and rejects. Walking through the wizard's steps in the browser
# is covered by demo_forms_spec.rb.
RSpec.describe "DemoForm form submission", :cm_admin, type: :request do
  let!(:user) { cm_admin_sign_in }
  let(:currency) { FactoryBot.create(:constant, :currency, name: "USD") }
  let(:valid_attributes) { {name: "Test Form", age: 30, currency_id: currency.id, user_id: user.id} }

  describe "a valid form" do
    it "creates the record and redirects to its show page" do
      result = cm_admin_create(DemoForm, valid_attributes)

      expect(result).to create_record(DemoForm).with(name: "Test Form", age: 30, currency:, user:)
      expect(result.response).to redirect_to(cm_admin_path(DemoForm, :show, result.record))
    end

    it "allows a blank URL" do
      expect(cm_admin_create(DemoForm, valid_attributes.merge(form_url: ""))).to create_record(DemoForm).with(form_url: "")
    end

    it "saves the email, phone and colour fields" do
      result = cm_admin_create(DemoForm, valid_attributes.merge(email: "test@example.com", phone: "+911234567890", theme_color: "#ff0000"))

      expect(result).to create_record(DemoForm).with(email: "test@example.com", phone: "+911234567890", theme_color: "#ff0000")
    end
  end

  describe "an invalid form" do
    it "rejects a missing name" do
      result = cm_admin_create(DemoForm, valid_attributes.except(:name))

      expect(result).to have_validation_error(:name, "can't be blank")
      expect(result).not_to create_record(DemoForm)
    end

    it "rejects a missing age" do
      expect(cm_admin_create(DemoForm, valid_attributes.except(:age))).to have_validation_error(:age, "can't be blank")
    end

    it "rejects a malformed URL" do
      expect(cm_admin_create(DemoForm, valid_attributes.merge(form_url: "invalid-url"))).to have_validation_error(:form_url, "must be a valid URL")
    end

    it "rejects a malformed email" do
      expect(cm_admin_create(DemoForm, valid_attributes.merge(email: "invalid-email"))).to have_validation_error(:email, "is invalid")
    end

    it "renders the form again with the errors" do
      result = cm_admin_create(DemoForm, {})

      expect(result.response).to have_http_status(:unprocessable_entity)
      expect(result.error_messages).to include("Name can't be blank", "Age can't be blank")
      expect(result.document.at_css("[name='demo_form[name]']")["class"]).to include("is-invalid")
    end
  end
end

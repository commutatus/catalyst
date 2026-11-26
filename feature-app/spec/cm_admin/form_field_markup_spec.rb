require "rails_helper"

RSpec.describe "Form field markup", type: :request do
  let(:leave_type) { FactoryBot.create(:leave_type, name: "Casual") }

  before { catalyst_sign_in }

  def field_types(selector = "[data-ct-field-name]")
    Nokogiri::HTML5(response.body).css("form #{selector}").to_h { |field| [field["data-ct-field-name"], field["data-ct-field-type"]] }
  end

  it "marks each field of the new form with its name and input type" do
    get catalyst_path(LeaveType, :new)

    expect(field_types).to include("name" => "string", "annual_quota" => "integer", "is_carry_forward" => "switch", "description" => "rich_text")
  end

  it "marks each field of the edit form, around the input it belongs to" do
    get catalyst_path(LeaveType, :edit, leave_type)

    wrapper = Nokogiri::HTML5(response.body).at_css("form [data-ct-field-name='name']")
    expect(wrapper["data-ct-field-type"]).to eq("string")
    expect(wrapper.at_css("input[name='leave_type[name]']")["value"]).to eq("Casual")
  end

  it "keeps data-cm-id on the inputs" do
    get catalyst_path(LeaveType, :new)

    expect(Nokogiri::HTML5(response.body).at_css("form input[data-cm-id='annual_quota']")).to be_present
  end

  it "marks the fields of a nested form" do
    demo_form = FactoryBot.create(:demo_form)
    demo_form.constant_maps.create!(constant: FactoryBot.create(:constant))
    constants_step = Catalyst::Model.find_by(name: "DemoForm").find_action(:edit).steps.index { |step| step.name == "Constants" }

    patch catalyst_path(DemoForm, :update, demo_form), params: {target_step: constants_step, demo_form: {name: demo_form.name}}
    follow_redirect! if response.redirect?

    nested = Nokogiri::HTML5(response.body).at_css("[data-controller~='cm-nested-forms'] [data-ct-field-name='constant_id']")
    expect(nested["data-ct-field-type"]).to eq("single_select")
  end
end

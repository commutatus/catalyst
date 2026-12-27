require "rails_helper"

RSpec.describe "Demo form field markup", type: :request do
  before { catalyst_sign_in }

  # Renders one step of the new form, without filling in the steps before it.
  def render_step(name)
    step = Catalyst::Model.find_by(name: "DemoForm").find_action(:new).steps.index { |candidate| candidate.name == name }
    post catalyst_path(DemoForm, :create), params: {target_step: step, demo_form: {name: "Test Form", age: 30}}

    expect(response).to have_http_status(:ok)
    Nokogiri::HTML5(response.body).at_css("#new_demo_form")
  end

  it "limits the number fields and shows the price's placeholder and helper text" do
    form = render_step("Details")
    price = form.at_css("input[name='demo_form[price]']")

    expect(form.at_css("input[name='demo_form[age]']")["data-behaviour"]).to eq("integer-only")
    expect(price["data-behaviour"]).to eq("decimal-only")
    expect(price["placeholder"]).to eq("Enter price")
    expect(form.text).to include("Price in USD")
  end

  it "renders date and datetime pickers with their mode and placeholder" do
    form = render_step("Timeline")

    {"birth_date" => ["date", "Select birth date"], "last_login_at" => ["datetime", "Select date and time"]}.each do |field, (mode, placeholder)|
      picker = form.at_css(".datepicker-wrapper:has(input[name='demo_form[#{field}]'])")

      expect(picker["data-datepicker-mode-value"]).to eq(mode)
      expect(picker.at_css("#demo_form_#{field}")["placeholder"]).to eq(placeholder)
    end
  end

  it "leaves a checkbox without a default value unchecked" do
    checkbox = render_step("Settings").at_css("input[type='checkbox'][name='demo_form[is_featured]']")

    expect(checkbox).to be_present
    expect(checkbox["checked"]).to be_nil
  end

  it "shows the contact fields' placeholder and helper texts" do
    form = render_step("Contact")

    expect(form.at_css("input[name='demo_form[theme_color]']")["placeholder"]).to eq("#000000")
    expect(form.text).to include("Must be a valid URL", "Include country code")
  end
end

require "rails_helper"

RSpec.describe "Show page field markup", type: :request do
  let(:leave_type) { FactoryBot.create(:leave_type, name: "Casual") }

  def fields(body) = Nokogiri::HTML5(body).css(".card-info[data-ct-field-name]")

  before { catalyst_sign_in }

  it "marks each field with its name" do
    get catalyst_path(LeaveType, :show, leave_type)

    name = fields(response.body).find { |field| field["data-ct-field-name"] == "name" }
    expect(name.at_css(".card-info__label").text).to eq("Name")
    expect(name.at_css(".card-info__description .inline-edit__value").text.squish).to eq("Casual")
  end

  it "marks each field with its type, string when the field declares none" do
    get catalyst_path(LeaveType, :show, leave_type)

    types = fields(response.body).to_h { |field| [field["data-ct-field-name"], field["data-ct-field-type"]] }
    expect(types).to include("name" => "string", "status" => "badge", "is_carry_forward" => "boolean")
  end

  it "marks every field the page declares and shows, and no others" do
    get catalyst_path(LeaveType, :show, leave_type)

    expect(fields(response.body).map { |field| field["data-ct-field-name"] }).to eq(
      %w[name status annual_quota is_carry_forward is_compensatory apply_before_days description created_at updated_at]
    )
  end

  it "marks a field whose value raised, which shows the error marker", catalyst_errors: :allow do
    allow_any_instance_of(LeaveType).to receive(:apply_before_days).and_raise("boom")

    errors = Catalyst::Testing::Smoke.capture_errors { get catalyst_path(LeaveType, :show, leave_type) }

    field = fields(response.body).find { |candidate| candidate["data-ct-field-name"] == "apply_before_days" }
    expect(field.text).to include(Catalyst::Testing::SWALLOWED_ERROR_MARKER)
    expect(errors.map(&:message)).to eq(["boom"])
  end
end

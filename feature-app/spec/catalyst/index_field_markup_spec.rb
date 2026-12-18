require "rails_helper"

RSpec.describe "Index table markup", type: :request do
  let!(:leave_type) { FactoryBot.create(:leave_type, name: "Casual") }
  let(:columns) { Catalyst::Model.find_by(name: "LeaveType").available_fields[:index] }

  before { catalyst_sign_in }

  def table = Nokogiri::HTML5(response.body).at_css("table.index-table")

  def names_and_types(cells) = cells.map { |cell| [cell["data-ct-field-name"], cell["data-ct-field-type"]] }

  it "marks each row with the id of its record" do
    get catalyst_path(LeaveType, :index)

    expect(table.css("tbody tr[data-ct-record-id]").map { |row| row["data-ct-record-id"] }).to include(leave_type.id.to_s)
  end

  it "marks each header and cell with the column's name and type" do
    get catalyst_path(LeaveType, :index)

    declared = columns.map { |column| [column.field_name.to_s, (column.field_type || :string).to_s] }
    expect(names_and_types(table.css("thead th[data-ct-field-name]"))).to eq(declared)
    expect(names_and_types(table.css("tbody tr[data-ct-record-id='#{leave_type.id}'] td[data-ct-field-name]"))).to eq(declared)
    expect(declared).to include(%w[name string])
  end

  it "keeps the attributes the engine's own scripts and styles use" do
    get catalyst_path(LeaveType, :index)

    expect(table.at_css("tr.body-row#row-#{leave_type.id}")).to be_present
    expect(table.at_css("td[data-column-name='name']")).to be_present
  end

  it "marks the rows and cells of an association tab" do
    balance = FactoryBot.create(:employee_leave_balance)

    get catalyst_path(User, :employee_leave_balances, balance.user)

    expect(table.at_css("tbody tr[data-ct-record-id='#{balance.id}'] td[data-ct-field-name][data-ct-field-type]")).to be_present
    expect(table.at_css("thead th[data-ct-field-name][data-ct-field-type]")).to be_present
  end
end

require "rails_helper"

RSpec.describe "cm_admin block evaluation order" do
  after { Catalyst::Model.delete_entity("EnumAfterConcernForm") }

  it "sees enums declared after the cm_admin block" do
    model = Class.new(ApplicationRecord) do
      self.table_name = "demo_forms"

      catalyst do
        actions only: %i[index]
        index do
          column :status
        end
      end

      enum :status, {draft: 0, published: 1}
    end
    stub_const("EnumAfterConcernForm", model)
    Catalyst.initialize_pending_model(model)

    cm_model = Catalyst::Model.find_by(name: "EnumAfterConcernForm")
    index_action = cm_model.available_actions.find { |action| action.name.to_s == "index" }
    status_filter = index_action.filters.find { |filter| filter.db_column_name.to_s == "status" }

    view = Object.new.extend(Catalyst::ViewHelpers)
    view.instance_variable_set(:@model, cm_model)

    expect(status_filter.filter_type).to eq(:multi_select)
    expect(view.filter_options_for(status_filter)).to include(%w[Draft draft], %w[Published published])
  end
end

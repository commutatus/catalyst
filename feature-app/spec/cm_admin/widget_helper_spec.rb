require "rails_helper"

RSpec.describe CmAdmin::ViewHelpers::WidgetHelper do
  let(:helper) do
    Class.new do
      include CmAdmin::ViewHelpers::WidgetHelper

      attr_accessor :params
    end.new
  end
  let(:table_widget) do
    double(sort_columns: [CmAdmin::Models::Sort.new(column: "created_at")])
  end

  describe "#scoped_sort_params" do
    it "permits only configured sort columns and their supported keys" do
      helper.params = ActionController::Parameters.new(
        sort: {
          created_at: {dir: "desc", type: "TIMESTAMP", extra: "ignored"},
          password: {dir: "asc"}
        }
      )
        
      expect(helper.send(:scoped_sort_params, table_widget)).to eq(
        "created_at" => {"dir" => "desc", "type" => "TIMESTAMP"}
      )
    end

    it "ignores a non-parameter sort value" do
      helper.params = {sort: "created_at"}

      expect(helper.send(:scoped_sort_params, table_widget)).to eq({})
    end

    it "returns empty hash when no sort params are present" do
      helper.params = {}

      expect(helper.send(:scoped_sort_params, table_widget)).to eq({})
    end

    it "returns empty hash when sort params are present but empty" do
      helper.params = {sort: {}}

      expect(helper.send(:scoped_sort_params, table_widget)).to eq({})
    end
  end
end

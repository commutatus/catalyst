require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::WidgetHelper do
  let(:helper) do
    Class.new do
      include Catalyst::ViewHelpers::WidgetHelper

      attr_accessor :params
      attr_reader :rendered

      def render(component)
        @rendered = component
      end
    end.new
  end
  let(:table_widget) do
    double(sort_columns: [Catalyst::Models::Sort.new(column: "created_at")])
  end

  describe "#render_metric" do
    before do
      helper.params = {}
      allow(helper).to receive(:apply_permission_scope) { |ar_object| ar_object }
      allow(helper).to receive(:scope_filters_to_dashboard).and_return({})
    end

    def rendered_component(source_value)
      owner = double(name: "User", summary_data: source_value)
      helper.render_metric(owner, :summary_data, "Summary", nil)
      helper.rendered
    end

    it "builds a metric card from a hash with a value" do
      expect(rendered_component({value: 5, previous: 3})).to be_a(Catalyst::UI::MetricCard::Component)
    end

    it "renders a data hash with no :value key instead of raising" do
      expect(rendered_component({"Recent" => 100}).formatted_value).to eq('{"Recent" => 100}')
    end
  end

  describe "a widget method that takes no records" do
    it "runs on the records the role's dashboard scope permits" do
      FactoryBot.create_list(:user, 2)
      permitted = User.where(id: User.first.id)
      User.define_singleton_method(:ct_spec_total) { count }
      helper.params = {}
      allow(helper).to receive(:apply_permission_scope).and_return(permitted)
      allow(helper).to receive(:scope_filters_to_dashboard).and_return({})

      expect(helper.send(:widget_data, User, :ct_spec_total)).to eq(1)
    ensure
      User.singleton_class.remove_method(:ct_spec_total)
    end
  end

  describe "#dashboard_widget_id" do
    let(:widget) { double(field_name: "recent_activity") }
    let(:widgets) { [double(field_name: "total_users"), widget] }

    before { allow(helper).to receive(:dashboard_widgets).and_return(widgets) }

    it "does not change when unrelated widgets shift the widget's index" do
      id = helper.dashboard_widget_id(widget)

      widgets.unshift(double(field_name: "extra_widget"))

      expect(helper.dashboard_widget_id(widget)).to eq(id)
    end

    it "keeps same-named widgets distinct" do
      duplicate = double(field_name: "recent_activity")
      widgets.push(duplicate)

      expect(helper.dashboard_widget_id(duplicate)).not_to eq(helper.dashboard_widget_id(widget))
    end

    it "reports a widget that is not in the dashboard's widget list" do
      allow(Catalyst).to receive(:report_error)

      helper.dashboard_widget_id(double(field_name: "orphan"))

      expect(Catalyst).to have_received(:report_error).with(an_instance_of(ArgumentError), widget: "orphan")
    end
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

    it "replaces a direction or type that isn't allowed" do
      helper.params = ActionController::Parameters.new(sort: {created_at: {dir: "asc, (SELECT 1)", type: "TEXT) --"}})

      expect(helper.send(:scoped_sort_params, table_widget)).to eq("created_at" => {"dir" => "asc", "type" => "STRING"})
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

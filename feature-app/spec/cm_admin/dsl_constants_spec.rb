require "spec_helper"
require "active_support"
require "active_support/core_ext"

models_dir = File.expand_path("../../../lib/cm_admin/models", __dir__)
require File.join(models_dir, "widget_data_source")
Dir[File.join(models_dir, "**/*.rb")].each { |f| require f }

# OPTION_KEYS mirrors each model's attr_accessor list — the runtime forwards
# options via `send("#{key}=", value)`, so drift between the two makes the
# OptionKeys cop flag valid keys (or miss real typos).
OPTION_MODELS = {
  field: [CmAdmin::Models::Field, %i[ar_model]],
  column: [CmAdmin::Models::Column, %i[ar_model]],
  form_field: [CmAdmin::Models::FormField, %i[ar_model]],
  nested_form_field: [CmAdmin::Models::NestedField, []],
  filter: [CmAdmin::Models::Filter, []],
  alert: [CmAdmin::Models::Alert, []],
  alert_box: [CmAdmin::Models::Alert, []],
  chart: [CmAdmin::Models::Chart, []],
  metric_card: [CmAdmin::Models::MetricCard, []]
}.freeze

RSpec.describe CmAdmin::DslConstants do
  OPTION_MODELS.each do |method, (model, extras)|
    it "OPTION_KEYS[#{method}] covers #{model}'s writable attributes" do
      writable = model.instance_methods.grep(/\A[a-z_]+=\z/).map { |m| m.to_s.delete_suffix("=").to_sym }
      missing = writable - CmAdmin::DslConstants::OPTION_KEYS[method]
      extra = CmAdmin::DslConstants::OPTION_KEYS[method] - writable - extras

      expect(missing).to be_empty, "#{model} has writable attrs not in OPTION_KEYS: #{missing}"
      expect(extra).to be_empty, "OPTION_KEYS[#{method}] has keys #{model} can't receive: #{extra}"
    end
  end
end

# KWARG_KEYS mirrors each DSL method's declared keyword params — an unknown
# key is ArgumentError at boot, and drift makes OptionKeys flag valid kwargs.
# `actions`/`mcp_actions`/`importable` live on CmAdmin::Model which can't
# load standalone (needs Rails) — their KWARG_KEYS entries are unreflected.
DSL_METHOD_SOURCE = %i[
  cm_index cm_dashboard cm_show cm_edit cm_new cm_destroy cm_section
  cm_show_section nested_form_section row title_icon kanban_view
  action_group tab custom_action bulk_action sort
].freeze

RSpec.describe "CmAdmin::DslConstants::KWARG_KEYS" do
  DSL_METHOD_SOURCE.each do |method|
    it "KWARG_KEYS[#{method}] matches the runtime keyword params" do
      declared = [CmAdmin::Models::DslMethod, CmAdmin::Models::Section, CmAdmin::Models::Row]
        .select { |m| m.method_defined?(method) }
        .flat_map { |m| m.instance_method(method).parameters }
        .select { |kind,| %i[key keyreq].include?(kind) }
        .map(&:last).uniq

      expect(CmAdmin::DslConstants::KWARG_KEYS[method].sort).to eq(declared.sort)
    end
  end
end

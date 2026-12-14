require "spec_helper"
require "active_support"
require "active_support/core_ext"

models_dir = File.expand_path("../../../lib/catalyst/models", __dir__)
require File.join(models_dir, "widget_data_source")
Dir[File.join(models_dir, "**/*.rb")].each { |f| require f }

# OPTION_KEYS mirrors each model's attr_accessor list — the runtime forwards
# options via `send("#{key}=", value)`, so drift between the two makes the
# OptionKeys cop flag valid keys (or miss real typos).
OPTION_MODELS = {
  field: [Catalyst::Models::Field, %i[ar_model]],
  column: [Catalyst::Models::Column, %i[ar_model]],
  form_field: [Catalyst::Models::FormField, %i[ar_model]],
  nested_form_field: [Catalyst::Models::NestedField, []],
  filter: [Catalyst::Models::Filter, []],
  alert: [Catalyst::Models::Alert, []],
  alert_box: [Catalyst::Models::Alert, []],
  chart: [Catalyst::Models::Chart, []],
  metric_card: [Catalyst::Models::MetricCard, []],
  table: [Catalyst::Models::Table, []]
}.freeze

RSpec.describe Catalyst::DslConstants do
  OPTION_MODELS.each do |method, (model, extras)|
    it "OPTION_KEYS[#{method}] covers #{model}'s writable attributes" do
      writable = model.instance_methods.grep(/\A[a-z_]+=\z/).map { |m| m.to_s.delete_suffix("=").to_sym }
      missing = writable - Catalyst::DslConstants::OPTION_KEYS[method]
      extra = Catalyst::DslConstants::OPTION_KEYS[method] - writable - extras

      expect(missing).to be_empty, "#{model} has writable attrs not in OPTION_KEYS: #{missing}"
      expect(extra).to be_empty, "OPTION_KEYS[#{method}] has keys #{model} can't receive: #{extra}"
    end
  end
end

# KWARG_KEYS mirrors each DSL method's declared keyword params — an unknown
# key is ArgumentError at boot, and drift makes OptionKeys flag valid kwargs.
# `actions`/`mcp_actions`/`importable` live on Catalyst::Model which can't
# load standalone (needs Rails) — their KWARG_KEYS entries are unreflected.
DSL_METHOD_SOURCE = %i[
  index dashboard show edit new destroy section
  show_section nested_form_section row title_icon kanban_view
  action_group tab custom_action bulk_action sort
].freeze

RSpec.describe "Catalyst::DslConstants::KWARG_KEYS" do
  DSL_METHOD_SOURCE.each do |method|
    it "KWARG_KEYS[#{method}] matches the runtime keyword params" do
      declared = [Catalyst::Models::DslMethod, Catalyst::Models::Section, Catalyst::Models::Row]
        .select { |m| m.method_defined?(method) }
        .flat_map { |m| m.instance_method(method).parameters }
        .select { |kind,| %i[key keyreq].include?(kind) }
        .map(&:last).uniq

      expect(Catalyst::DslConstants::KWARG_KEYS[method].sort).to eq(declared.sort)
    end
  end
end

# POSITIONAL_ARITY is derivable from method signatures: required + optional
# positional params (excluding keys/rest/block). Methods that exist on
# several receivers (e.g. alert_box on Model and Section) take the union.
# Catalyst::Model methods (mutators, actions, importable) aren't loadable
# standalone — their entries stay hand-maintained.
POSITIONAL_METHOD_SOURCE = DSL_METHOD_SOURCE + %i[
  field form_field nested_form_field chart metric_card table alert alert_box
  all_db_columns filter paginate
].freeze

RSpec.describe "Catalyst::DslConstants::POSITIONAL_ARITY" do
  POSITIONAL_METHOD_SOURCE.each do |method|
    it "POSITIONAL_ARITY[#{method}] matches the runtime positional params" do
      ranges = [Catalyst::Models::DslMethod, Catalyst::Models::Section,
        Catalyst::Models::Row, Catalyst::Models::Table]
        .select { |m| m.method_defined?(method) }
        .map { |m| m.instance_method(method).parameters }
        .map do |params|
          skip "method has a rest arg" if params.any? { |kind,| kind == :rest }

          req = params.count { |kind,| kind == :req }
          req..(req + params.count { |kind,| kind == :opt })
        end

      next if ranges.empty? # not reflectable standalone — hand-maintained

      expected = ranges.map(&:begin).min..ranges.map(&:end).max
      expect(Catalyst::DslConstants::POSITIONAL_ARITY[method]).to eq(expected)
    end
  end

  Catalyst::DslConstants::REQUIRED_KWARGS.each do |method, keys|
    it "REQUIRED_KWARGS[#{method}] keys exist in the method signature" do
      declared = [Catalyst::Models::DslMethod, Catalyst::Models::Section,
        Catalyst::Models::Row, Catalyst::Models::Table]
        .select { |m| m.method_defined?(method) }
        .flat_map { |m| m.instance_method(method).parameters }
        .select { |kind,| %i[key keyreq].include?(kind) }
        .map(&:last).uniq

      next skip "method not reflectable standalone" if declared.empty?

      expect(keys - declared).to be_empty,
        "#{method} REQUIRED_KWARGS not in signature: #{keys - declared}"
    end
  end
end

RSpec.describe "Catalyst::DslConstants::DEFAULT_ACTION_NAMES" do
  it "matches Catalyst::DEFAULT_ACTIONS keys" do
    require File.expand_path("../../../lib/catalyst/constants", __dir__)
    expect(Catalyst::DslConstants::DEFAULT_ACTION_NAMES.sort).to eq(Catalyst::DEFAULT_ACTIONS.keys.sort)
  end
end

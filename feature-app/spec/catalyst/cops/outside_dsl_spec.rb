require "spec_helper"
require "catalyst/cops/cops_helper"

# Companion to valid_dsl_spec: bare calls with DSL method names OUTSIDE
# `catalyst` are ordinary Ruby and must stay silent for every cop.
RSpec.describe "Catalyst cops on non-DSL calls" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  let(:plain_ruby) do
    <<~RUBY
      def report(rows)
        rows.sort { |a, b| a <=> b }
        items.filter { |i| i.active? }
        column = widths.first
        field :name, field_type: :badge
        form_field :email, input_tpye: :email
        nested_form_field :items, grid_col_count: 4
        step { process }
        tab :one
        filter :status, :bogus
        sort column: :name, default_direction: :sideways
        section "s"
        dashboard
      end
    RUBY
  end

  RuboCop::Cop::Catalyst.constants.each do |const_name|
    cop_class = RuboCop::Cop::Catalyst.const_get(const_name)
    next unless cop_class.is_a?(Class) && cop_class < RuboCop::Cop::Base

    describe cop_class.cop_name do
      subject(:cop) { cop_class.new }

      it "produces no offenses" do
        expect_no_offenses(plain_ruby)
      end
    end
  end
end

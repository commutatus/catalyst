require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::FilterArgs do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for array columns with a non-search type" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          filter %i[a b], :multi_select
                 ^^^^^^^ CmAdmin/FilterArgs: An array of column names is only allowed for `:search` filters.
        end
      end
    RUBY
  end

  it "does not flag a single-element array or a string search type" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          filter %i[a], :multi_select
          filter %i[a b], "search"
        end
      end
    RUBY
  end

  it "registers an offense for an unknown filter type" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          filter :state, :bogus_type
                         ^^^^^^^^^^^ CmAdmin/FilterArgs: Unknown filter type `:bogus_type`.
        end
      end
    RUBY
  end

  it "registers an offense when the options hash replaces the filter type" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          filter :name, placeholder: "Search"
                        ^^^^^^^^^^^^^^^^^^^^^ CmAdmin/FilterArgs: Provide a filter type before the options hash (:date, :multi_select, :range, :search, :single_select, :string).
        end
      end
    RUBY
  end

  it "registers an offense for an invalid string filter type" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          filter :state, "bogus_type"
                         ^^^^^^^^^^^^ CmAdmin/FilterArgs: Unknown filter type `"bogus_type"`.
        end
      end
    RUBY
  end

  it "does not flag valid filters" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          filter %i[email first_name], :search, placeholder: "Search"
          filter :status, :multi_select
          filter :state, "multi_select"
          filter :created_at, :date
          filter :enum_col
        end
      end
    RUBY
  end

  it "ignores Array#filter-style calls outside cm_admin" do
    expect_no_offenses(<<~RUBY)
      records.filter { |row| row.active? }.sort
    RUBY
  end
end

require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::NestedFieldOptions do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a grid_column_count outside 1-12" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          cm_section "x" do
            nested_form_field :items, grid_column_count: 13
                                                         ^^ CmAdmin/NestedFieldOptions: `grid_column_count` must be between 1 and 12.
          end
        end
      end
    RUBY
  end

  it "registers an offense for an unknown default_view_type" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          cm_section "x" do
            nested_form_field :items, default_view_type: :cards
                                                         ^^^^^^ CmAdmin/NestedFieldOptions: Unknown `default_view_type` `:cards`. Valid: :table, :grid.
          end
        end
      end
    RUBY
  end

  it "registers an offense for a string default_view_type" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          cm_section "x" do
            nested_form_field :items, default_view_type: "table"
                                                         ^^^^^^^ CmAdmin/NestedFieldOptions: Unknown `default_view_type` `"table"`. Valid: :table, :grid.
          end
        end
      end
    RUBY
  end

  it "does not flag valid, nil or dynamic options" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_new do
          cm_section "x" do
            nested_form_field :items, grid_column_count: 4, default_view_type: :grid
            nested_form_field :things, grid_column_count: nil, default_view_type: VIEW
          end
        end
      end
    RUBY
  end

  it "registers an offense for a non-hash options argument" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          cm_section "x" do
            nested_form_field :items, "opts"
                                      ^^^^^^ CmAdmin/NestedFieldOptions: Options must be a hash.
          end
        end
      end
    RUBY
  end
end

require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::NestedFieldOptions do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a grid_column_count outside 1-12" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          section "x" do
            nested_form_field :items, grid_column_count: 13
                                                         ^^ Catalyst/NestedFieldOptions: `grid_column_count` must be between 1 and 12.
          end
        end
      end
    RUBY
  end

  it "registers an offense for an unknown default_view_type" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          section "x" do
            nested_form_field :items, default_view_type: :cards
                                                         ^^^^^^ Catalyst/NestedFieldOptions: Unknown `default_view_type` `:cards`. Valid: :table, :grid.
          end
        end
      end
    RUBY
  end

  it "registers an offense for a string default_view_type" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          section "x" do
            nested_form_field :items, default_view_type: "table"
                                                         ^^^^^^^ Catalyst/NestedFieldOptions: Unknown `default_view_type` `"table"`. Valid: :table, :grid.
          end
        end
      end
    RUBY
  end

  it "does not flag valid, nil or dynamic options" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        new do
          section "x" do
            nested_form_field :items, grid_column_count: 4, default_view_type: :grid
            nested_form_field :things, grid_column_count: nil, default_view_type: VIEW
          end
        end
      end
    RUBY
  end

  it "registers an offense for a non-hash options argument" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          section "x" do
            nested_form_field :items, "opts"
                                      ^^^^^^ Catalyst/NestedFieldOptions: Options must be a hash.
          end
        end
      end
    RUBY
  end
end

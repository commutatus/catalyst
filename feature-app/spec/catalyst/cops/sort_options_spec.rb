require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::SortOptions do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "does not flag a well-formed sort" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          sort column: "created_at", display_name: "Created At", default_direction: "desc"
          sort column: :verified_at, datatype: "TIMESTAMP", default_direction: :ASC
        end
      end
    RUBY
  end

  it "flags a missing column option" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          sort display_name: "Created"
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/SortOptions: `sort` requires a `column:` option.
        end
      end
    RUBY
  end

  it "flags a nil column option" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          sort column: nil, display_name: "Created"
                       ^^^ Catalyst/SortOptions: `sort column: nil` normalizes to an empty name — the sort is silently ignored.
        end
      end
    RUBY
  end

  it "flags positional arguments" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          sort "created_at"
          ^^^^^^^^^^^^^^^^^ Catalyst/SortOptions: `sort` requires a `column:` option.
               ^^^^^^^^^^^^ Catalyst/SortOptions: `sort` accepts keyword options only.
        end
      end
    RUBY
  end

  it "warns on an invalid default_direction literal" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          sort column: "x", default_direction: "down"
                                               ^^^^^^ Catalyst/SortOptions: Invalid `default_direction` `"down"` — silently normalized to `asc` (valid: asc, desc).
        end
      end
    RUBY
  end

  it "warns on an invalid datatype literal" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          sort column: "x", datatype: "STRIN"
                                      ^^^^^^^ Catalyst/SortOptions: Invalid `datatype` `"STRIN"` — silently normalized to `STRING` (valid: STRING, INTEGER, NUMERIC, DATE, TIMESTAMP).
        end
      end
    RUBY
  end

  it "warns when the same column is sorted twice" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          sort column: "created_at"
          sort column: :created_at, display_name: "Created"
                       ^^^^^^^^^^^ Catalyst/SortOptions: `sort` for column `created_at` is already declared — it silently replaces the earlier one.
        end
      end
    RUBY
  end

  it "does not flag same-column sorts on different conditional branches" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          if flag
            sort column: "x"
          else
            sort column: "x", default_direction: "desc"
          end
        end
      end
    RUBY
  end

  it "flags duplicate sorts across different index blocks" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          sort column: "x"
        end
        index do
          sort column: "x"
                       ^^^ Catalyst/SortOptions: `sort` for column `x` is already declared — it silently replaces the earlier one.
        end
      end
    RUBY
  end

  it "skips dynamic values and non-DSL sort calls" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          sort column: COL, datatype: DT
        end
      end
      def other
        list.sort { |a, b| a <=> b }
      end
    RUBY
  end

  it "flags a sort on an if arm replaced by one after the if" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          if flag
            sort column: :name
          end
          sort column: :name
                       ^^^^^ Catalyst/SortOptions: `sort` for column `name` is already declared — it silently replaces the earlier one.
        end
      end
    RUBY
  end

  it "does not flag same-column sorts on opposite if arms" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          if flag
            sort column: :name
          else
            sort column: :name
          end
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::SortOptions missing column stays an error" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::SortOptions.new }

  it "errors when column: is absent entirely" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          sort display_name: "Created"
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/SortOptions: `sort` requires a `column:` option.
        end
      end
    RUBY
  end
end

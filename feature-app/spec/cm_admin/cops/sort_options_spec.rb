require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::SortOptions do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "does not flag a well-formed sort" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          sort column: "created_at", display_name: "Created At", default_direction: "desc"
          sort column: :verified_at, datatype: "TIMESTAMP", default_direction: :ASC
        end
      end
    RUBY
  end

  it "flags a missing column option" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          sort display_name: "Created"
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/SortOptions: `sort` requires a `column:` option.
        end
      end
    RUBY
  end

  it "flags a nil column option" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          sort column: nil, display_name: "Created"
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/SortOptions: `sort` requires a `column:` option.
        end
      end
    RUBY
  end

  it "flags positional arguments" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          sort "created_at"
          ^^^^^^^^^^^^^^^^^ CmAdmin/SortOptions: `sort` requires a `column:` option.
               ^^^^^^^^^^^^ CmAdmin/SortOptions: `sort` accepts keyword options only.
        end
      end
    RUBY
  end

  it "warns on an invalid default_direction literal" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          sort column: "x", default_direction: "down"
                                               ^^^^^^ CmAdmin/SortOptions: Invalid `default_direction` `"down"` — silently normalized to `asc` (valid: asc, desc).
        end
      end
    RUBY
  end

  it "warns on an invalid datatype literal" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          sort column: "x", datatype: "STRIN"
                                      ^^^^^^^ CmAdmin/SortOptions: Invalid `datatype` `"STRIN"` — silently normalized to `STRING` (valid: STRING, INTEGER, NUMERIC, DATE, TIMESTAMP).
        end
      end
    RUBY
  end

  it "warns when the same column is sorted twice" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          sort column: "created_at"
          sort column: :created_at, display_name: "Created"
                       ^^^^^^^^^^^ CmAdmin/SortOptions: `sort` for column `created_at` is already declared — it silently replaces the earlier one.
        end
      end
    RUBY
  end

  it "does not flag same-column sorts on different conditional branches" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          if flag
            sort column: "x"
          else
            sort column: "x", default_direction: "desc"
          end
        end
      end
    RUBY
  end

  it "flags duplicate sorts across different cm_index blocks" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          sort column: "x"
        end
        cm_index do
          sort column: "x"
                       ^^^ CmAdmin/SortOptions: `sort` for column `x` is already declared — it silently replaces the earlier one.
        end
      end
    RUBY
  end

  it "skips dynamic values and non-DSL sort calls" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          sort column: COL, datatype: DT
        end
      end
      def other
        list.sort { |a, b| a <=> b }
      end
    RUBY
  end
end

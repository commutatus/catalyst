require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::OptionKeys do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a typo'd option key" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          step "One" do
            form_field :email, input_tpye: :email
                               ^^^^^^^^^^ Catalyst/OptionKeys: Unknown option `input_tpye` for `form_field` — raises at boot.
          end
        end
      end
    RUBY
  end

  it "registers an offense for an unknown nested_form_field key" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          step "One" do
            nested_form_field :items, grid_col_count: 4 do
                                      ^^^^^^^^^^^^^^ Catalyst/OptionKeys: Unknown option `grid_col_count` for `nested_form_field` — raises at boot.
            end
          end
        end
      end
    RUBY
  end

  it "warns instead of erroring for a nil-valued unknown key on nil-guarded methods" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          section "x" do
            field :name, copyible: nil
                         ^^^^^^^^ Catalyst/OptionKeys: Unknown option `copyible` for `field` — silently ignored.
          end
        end
      end
    RUBY
  end

  it "warns that a non-literal unknown key may crash on nil-guarded methods" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          section "x" do
            field :name, copyible: compute_flag
                         ^^^^^^^^ Catalyst/OptionKeys: Unknown option `copyible` for `field` — NoMethodError at boot if the value is non-nil.
          end
        end
      end
    RUBY
  end

  it "flags unknown keys inside filter option hashes" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          filter :status, :single_select, place_holder: "Status"
                                          ^^^^^^^^^^^^ Catalyst/OptionKeys: Unknown option `place_holder` for `filter` — raises at boot.
        end
      end
    RUBY
  end

  it "does not flag valid option keys or splat-hidden hashes" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :status, field_type: :badge, lockable: true, add_to_filter: false
          filter :status, :single_select, placeholder: "Status", display_if: ->(o) { o.active? }
        end
        new do
          step "One" do
            form_field :email, input_type: :email, is_required: true
          end
        end
        show do
          section "x" do
            field :name, copyable: true, **field_opts
            field :price, unknowable: 1, **field_opts
          end
        end
      end
    RUBY
  end

  it "flags an unknown keyword on kwarg-signature methods" do
    expect_offense(<<~RUBY)
      catalyst do
        index dispaly_name: "x" do
              ^^^^^^^^^^^^ Catalyst/OptionKeys: Unknown option `dispaly_name` for `index` — raises ArgumentError at boot.
        end
        custom_action name: :x, colr: :red do
                                ^^^^ Catalyst/OptionKeys: Unknown option `colr` for `custom_action` — raises ArgumentError at boot.
        end
      end
    RUBY
  end

  it "warns for keys silently dropped by table/all_db_columns" do
    expect_offense(<<~RUBY)
      catalyst do
        dashboard :dash do
          row do
            section "s" do
              table :users, perpage: 5 do
                            ^^^^^^^ Catalyst/OptionKeys: Unknown option `perpage` for `table` — silently ignored.
              end
            end
          end
        end
      end
    RUBY
  end

  it "still flags an unknown key placed after a splat" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          section "x" do
            field :price, **field_opts, unknowable: 1
                                        ^^^^^^^^^^ Catalyst/OptionKeys: Unknown option `unknowable` for `field` — raises at boot.
          end
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::OptionKeys value enums" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::OptionKeys.new }

  it "flags invalid and nil importer_type values" do
    expect_offense(<<~RUBY)
      catalyst do
        importable class_name: "X", importer_type: :bogus
                                                   ^^^^^^ Catalyst/OptionKeys: `importer_type:` for `importable` must be one of :default_importer, :custom_importer — raises at boot.
        importable class_name: "X", importer_type: nil
                                                   ^^^ Catalyst/OptionKeys: `importer_type:` for `importable` must be one of :default_importer, :custom_importer — raises at boot.
      end
    RUBY
  end

  it "flags invalid show_on_index but allows nil" do
    expect_offense(<<~RUBY)
      catalyst do
        dashboard "d", show_on_index: "yes"
                                      ^^^^^ Catalyst/OptionKeys: `show_on_index:` for `dashboard` must be one of true, false — raises at boot.
      end
    RUBY
  end

  it "accepts valid values" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        importable class_name: "X", importer_type: :default_importer
        importable class_name: "X", importer_type: "custom_importer"
        dashboard "d", show_on_index: true
        dashboard "d", show_on_index: nil
        dashboard "d", show_on_index: flag
      end
    RUBY
  end

  it "errors on a non-callable display_if literal" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :title, display_if: "yes"
                                     ^^^^^ Catalyst/OptionKeys: `display_if:` for `column` must be a callable — "yes" raises NoMethodError at request time.
        end
      end
    RUBY
  end

  it "errors on a display_if lambda with the wrong arity" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :title, display_if: -> {}
                                     ^^^^^ Catalyst/OptionKeys: `display_if:` for `column` is called with 1 argument(s) — this lambda takes 0 and raises ArgumentError.
        end
      end
    RUBY
  end

  it "accepts a display_if proc of any arity" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :title, display_if: proc { true }
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::OptionKeys per-method callable arities" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::OptionKeys.new }

  it "allows arity-1 lambdas on nested-form predicates" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        new do
          section "s" do
            nested_form_field :items, is_creatable: ->(record) { record.ok? }, is_positionable: ->(_) { true } do
              form_field :name
            end
          end
        end
      end
    RUBY
  end

  it "errors on a zero-arity nested-form predicate" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        new do
          section "s" do
            nested_form_field :items, is_deletable: -> { true } do
                                                    ^^^^^^^^^^^ Catalyst/OptionKeys: `is_deletable:` for `nested_form_field` is called with 1 argument(s) — this lambda takes 0 and raises ArgumentError.
              form_field :name
            end
          end
        end
      end
    RUBY
  end

  it "errors on a literal non-callable predicate" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        new do
          section "s" do
            nested_form_field :items, show_serial_numbers: true do
                                                           ^^^^ Catalyst/OptionKeys: `show_serial_numbers:` for `nested_form_field` must be a callable — true raises NoMethodError at request time.
              form_field :name
            end
          end
        end
      end
    RUBY
  end

  it "allows literals and arity-1 lambdas on form_field default_value" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        new do
          section "s" do
            form_field :status, default_value: "draft"
            form_field :flag, default_value: true
            form_field :age, default_value: ->(record) { record.age }
          end
        end
      end
    RUBY
  end

  it "errors on a wrong-arity default_value lambda" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        new do
          section "s" do
            form_field :age, default_value: -> { 42 }
                                            ^^^^^^^^^ Catalyst/OptionKeys: `default_value:` for `form_field` is called with 1 argument(s) — this lambda takes 0 and raises ArgumentError.
          end
        end
      end
    RUBY
  end

  it "allows two-arity display_if on form-context methods" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        new do
          section "s", display_if: ->(record, params) { record.x && params[:y] } do
            form_field :name, display_if: ->(record, params) { params[:z] }
          end
        end
      end
    RUBY
  end

  it "errors on two-arity display_if outside form contexts" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          column :title, display_if: ->(a, b) { true }
                                     ^^^^^^^^^^^^^^^^^ Catalyst/OptionKeys: `display_if:` for `column` is called with 1 argument(s) — this lambda takes 2 and raises ArgumentError.
        end
      end
    RUBY
  end

  it "counts optional and rest params correctly" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          column :a, display_if: ->(a, b = nil) { true }
          column :b, display_if: ->(a, *rest) { true }
        end
      end
    RUBY
  end

  it "checks success_message at arity 1 and error_message at arity 2 on custom_action" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          custom_action name: :x, display_type: :modal, verb: :post, success_message: ->(r) { "ok" }, error_message: ->(r, errs) { "bad" }
        end
      end
    RUBY
  end

  it "errors on a two-arity success_message on custom_action" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          custom_action name: :x, display_type: :modal, verb: :post, success_message: ->(a, b) { "ok" }
                                                                                      ^^^^^^^^^^^^^^^^^ Catalyst/OptionKeys: `success_message:` for `custom_action` is called with 1 argument(s) — this lambda takes 2 and raises ArgumentError.
        end
      end
    RUBY
  end

  it "errors on a two-arity error_message on bulk_action" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          bulk_action name: :x, display_type: :modal, error_message: ->(a, b) { "bad" }
                                                                     ^^^^^^^^^^^^^^^^^^ Catalyst/OptionKeys: `error_message:` for `bulk_action` is called with 1 argument(s) — this lambda takes 2 and raises ArgumentError.
        end
      end
    RUBY
  end
end

require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::OptionKeys do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a typo'd option key" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          step "One" do
            form_field :email, input_tpye: :email
                               ^^^^^^^^^^ CmAdmin/OptionKeys: Unknown option `input_tpye` for `form_field` — raises NoMethodError at boot.
          end
        end
      end
    RUBY
  end

  it "registers an offense for an unknown nested_form_field key" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          step "One" do
            nested_form_field :items, grid_col_count: 4 do
                                      ^^^^^^^^^^^^^^ CmAdmin/OptionKeys: Unknown option `grid_col_count` for `nested_form_field` — raises NoMethodError at boot.
            end
          end
        end
      end
    RUBY
  end

  it "warns instead of erroring for a nil-valued unknown key on nil-guarded methods" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          cm_section "x" do
            field :name, copyible: nil
                         ^^^^^^^^ CmAdmin/OptionKeys: Unknown option `copyible` for `field` — silently ignored.
          end
        end
      end
    RUBY
  end

  it "warns that a non-literal unknown key may crash on nil-guarded methods" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          cm_section "x" do
            field :name, copyible: compute_flag
                         ^^^^^^^^ CmAdmin/OptionKeys: Unknown option `copyible` for `field` — NoMethodError at boot if the value is non-nil.
          end
        end
      end
    RUBY
  end

  it "flags unknown keys inside filter option hashes" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          filter :status, :single_select, place_holder: "Status"
                                          ^^^^^^^^^^^^ CmAdmin/OptionKeys: Unknown option `place_holder` for `filter` — raises NoMethodError at boot.
        end
      end
    RUBY
  end

  it "does not flag valid option keys or splat-hidden hashes" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          column :status, field_type: :badge, lockable: true, add_to_filter: false
          filter :status, :single_select, placeholder: "Status", display_if: ->(o) { o.active? }
        end
        cm_new do
          step "One" do
            form_field :email, input_type: :email, is_required: true
          end
        end
        cm_show do
          cm_section "x" do
            field :name, copyable: true, **field_opts
            field :price, unknowable: 1, **field_opts
          end
        end
      end
    RUBY
  end

  it "flags an unknown keyword on kwarg-signature methods" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index dispaly_name: "x" do
                 ^^^^^^^^^^^^ CmAdmin/OptionKeys: Unknown option `dispaly_name` for `cm_index` — raises ArgumentError at boot.
        end
        custom_action name: :x, colr: :red do
                                ^^^^ CmAdmin/OptionKeys: Unknown option `colr` for `custom_action` — raises ArgumentError at boot.
        end
      end
    RUBY
  end

  it "warns for keys silently dropped by table/all_db_columns" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_dashboard :dash do
          row do
            cm_section "s" do
              table :users, perpage: 5 do
                            ^^^^^^^ CmAdmin/OptionKeys: Unknown option `perpage` for `table` — silently ignored.
              end
            end
          end
        end
      end
    RUBY
  end

  it "still flags an unknown key placed after a splat" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          cm_section "x" do
            field :price, **field_opts, unknowable: 1
                                        ^^^^^^^^^^ CmAdmin/OptionKeys: Unknown option `unknowable` for `field` — raises NoMethodError at boot.
          end
        end
      end
    RUBY
  end
end

RSpec.describe "CmAdmin::OptionKeys value enums" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::OptionKeys.new }

  it "flags invalid and nil importer_type values" do
    expect_offense(<<~RUBY)
      cm_admin do
        importable class_name: "X", importer_type: :bogus
                                                   ^^^^^^ CmAdmin/OptionKeys: `importer_type:` for `importable` must be one of :default_importer, :custom_importer — raises at boot.
        importable class_name: "X", importer_type: nil
                                                   ^^^ CmAdmin/OptionKeys: `importer_type:` for `importable` must be one of :default_importer, :custom_importer — raises at boot.
      end
    RUBY
  end

  it "flags invalid show_on_index but allows nil" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_dashboard "d", show_on_index: "yes"
                                         ^^^^^ CmAdmin/OptionKeys: `show_on_index:` for `cm_dashboard` must be one of true, false — raises at boot.
      end
    RUBY
  end

  it "accepts valid values" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        importable class_name: "X", importer_type: :default_importer
        importable class_name: "X", importer_type: "custom_importer"
        cm_dashboard "d", show_on_index: true
        cm_dashboard "d", show_on_index: nil
        cm_dashboard "d", show_on_index: flag
      end
    RUBY
  end
end

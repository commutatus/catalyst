require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::MissingArgument do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a zero-arg column call" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column
          ^^^^^^ Catalyst/MissingArgument: `column` accepts 1–2 positional argument(s); this call raises ArgumentError at boot.
        end
      end
    RUBY
  end

  it "registers an offense for a one-arg tab call" do
    expect_offense(<<~RUBY)
      catalyst do
        tab :users
        ^^^^^^^^^^ Catalyst/MissingArgument: `tab` accepts 2 positional argument(s); this call raises ArgumentError at boot.
      end
    RUBY
  end

  it "registers an offense for a step with no name" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          step do
          ^^^^ Catalyst/MissingArgument: `step` accepts 1 positional argument(s); this call raises ArgumentError at boot.
            form_field :x
          end
        end
      end
    RUBY
  end

  it "registers an offense for a positional arg on a keyword-only method" do
    expect_offense(<<~RUBY)
      catalyst do
        index("extra") do
        ^^^^^^^^^^^^^^ Catalyst/MissingArgument: `index` accepts no positional argument(s); this call raises ArgumentError at boot.
        end
        section "a", "b" do
        ^^^^^^^^^^^^^^^^ Catalyst/MissingArgument: `section` accepts 1 positional argument(s); this call raises ArgumentError at boot.
        end
        kanban_view
        ^^^^^^^^^^^ Catalyst/MissingArgument: `kanban_view` accepts 1 positional argument(s); this call raises ArgumentError at boot.
      end
    RUBY
  end

  it "registers an offense for a braced hash on a keyword-only method" do
    expect_offense(<<~RUBY)
      catalyst do
        index({view_type: :card}) do
        ^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/MissingArgument: `index` accepts no positional argument(s); this call raises ArgumentError at boot.
        end
      end
    RUBY
  end

  it "does not flag calls within arity, splats, or zero-required methods" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        tab :users, :index
        action_group "g", icon_name: "fa" do
        end
        index(view_type: :card) do
          column :email
          column :name, field_type: :badge
          column(*columns)
          table :items, title: "T", &cols
          filter :x, :search, placeholder: "p"
          form_field :f, input_type: :string
        end
        new do
          step "s" do
            form_field :f, {input_type: :string}
          end
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::MissingArgument required kwargs" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::MissingArgument.new }

  it "flags importable missing required kwargs" do
    expect_offense(<<~RUBY)
      catalyst do
        importable class_name: "X"
        ^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/MissingArgument: `importable` requires `importer_type:` — omitting raises ArgumentError at boot.
        importable
        ^^^^^^^^^^ Catalyst/MissingArgument: `importable` requires `class_name:`, `importer_type:` — omitting raises ArgumentError at boot.
      end
    RUBY
  end

  it "accepts complete importable and kwsplat forms" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        importable class_name: "X", importer_type: :default_importer
        importable class_name: "X", importer_type: "custom_importer"
        importable **opts
      end
    RUBY
  end
end

RSpec.describe "Catalyst::MissingArgument iterator scoping" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::MissingArgument.new }

  it "flags DSL calls inside eager iterator blocks" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          FIELDS.each do |f|
            column
            ^^^^^^ Catalyst/MissingArgument: `column` accepts 1–2 positional argument(s); this call raises ArgumentError at boot.
          end
        end
      end
    RUBY
  end

  it "ignores calls inside lazy chains and deferred blocks" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          items.lazy.map { column }
          define_method(:x) { column }
          obj.instance_eval { column }
        end
      end
    RUBY
  end

  it "errors on a literal wrong-shaped options argument" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          section "s" do
            chart :visits, "not a hash"
                           ^^^^^^^^^^^^ Catalyst/MissingArgument: `chart` expects a hash here — `"not a hash"` raises NoMethodError at boot.
          end
        end
      end
    RUBY
  end

  it "errors on a String or Array to section-level alert_box — `options.each` raises" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          section "s" do
            alert_box "not a hash"
                      ^^^^^^^^^^^^ Catalyst/MissingArgument: `alert_box` expects a hash here — `"not a hash"` raises NoMethodError at boot.
            alert_box [1]
                      ^^^ Catalyst/MissingArgument: `alert_box` expects a hash here — `[1]` raises NoMethodError at boot.
          end
        end
      end
    RUBY
  end

  it "errors on a String to all_db_columns — `include?` raises TypeError" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          all_db_columns "not a hash"
                         ^^^^^^^^^^^^ Catalyst/MissingArgument: `all_db_columns` expects a hash here — `"not a hash"` raises NoMethodError at boot.
        end
      end
    RUBY
  end

  it "warns on an Array to all_db_columns — `include?` answers false and it is ignored" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          all_db_columns [1]
                         ^^^ Catalyst/MissingArgument: `all_db_columns` expects a hash here — `[1]` is silently ignored.
        end
      end
    RUBY
  end

  it "errors on custom_action missing verb and display_type" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          custom_action name: :x
          ^^^^^^^^^^^^^^^^^^^^^^ Catalyst/MissingArgument: `custom_action` requires `verb:`, `display_type:` — omitting raises ArgumentError at boot.
        end
      end
    RUBY
  end

  it "errors on bulk_action missing display_type" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          bulk_action name: :x do
          ^^^^^^^^^^^^^^^^^^^^ Catalyst/MissingArgument: `bulk_action` requires `display_type:` — omitting raises ArgumentError at boot.
          end
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::MissingArgument alert_box receivers and string keys" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::MissingArgument.new }

  it "errors on a positional hash to model-level alert_box" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          alert_box({header: "x"})
          ^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/MissingArgument: `alert_box` accepts no positional argument(s); this call raises ArgumentError at boot.
        end
      end
    RUBY
  end

  it "allows a positional options hash to section-level alert_box" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        show do
          section "s" do
            alert_box({header: "x"})
          end
        end
      end
    RUBY
  end

  it "errors on string hash keys masquerading as kwargs" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          custom_action("name" => "x", "verb" => :post, "display_type" => :modal)
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/MissingArgument: `custom_action` requires `name:`, `verb:`, `display_type:` — omitting raises ArgumentError at boot.
        end
      end
    RUBY
  end
end

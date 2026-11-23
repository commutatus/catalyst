require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::MissingArgument do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a zero-arg column call" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column
          ^^^^^^ CmAdmin/MissingArgument: `column` accepts 1–2 positional argument(s); this call raises ArgumentError at boot.
        end
      end
    RUBY
  end

  it "registers an offense for a one-arg tab call" do
    expect_offense(<<~RUBY)
      cm_admin do
        tab :users
        ^^^^^^^^^^ CmAdmin/MissingArgument: `tab` accepts 2 positional argument(s); this call raises ArgumentError at boot.
      end
    RUBY
  end

  it "registers an offense for a step with no name" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          step do
          ^^^^ CmAdmin/MissingArgument: `step` accepts 1 positional argument(s); this call raises ArgumentError at boot.
            form_field :x
          end
        end
      end
    RUBY
  end

  it "registers an offense for a positional arg on a keyword-only method" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index("extra") do
        ^^^^^^^^^^^^^^^^^ CmAdmin/MissingArgument: `cm_index` accepts no positional argument(s); this call raises ArgumentError at boot.
        end
        cm_section "a", "b" do
        ^^^^^^^^^^^^^^^^^^^ CmAdmin/MissingArgument: `cm_section` accepts 1 positional argument(s); this call raises ArgumentError at boot.
        end
        kanban_view
        ^^^^^^^^^^^ CmAdmin/MissingArgument: `kanban_view` accepts 1 positional argument(s); this call raises ArgumentError at boot.
      end
    RUBY
  end

  it "registers an offense for a braced hash on a keyword-only method" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index({view_type: :card}) do
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/MissingArgument: `cm_index` accepts no positional argument(s); this call raises ArgumentError at boot.
        end
      end
    RUBY
  end

  it "does not flag calls within arity, splats, or zero-required methods" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        tab :users, :index
        action_group "g", icon_name: "fa" do
        end
        cm_index(view_type: :card) do
          column :email
          column :name, field_type: :badge
          column(*columns)
          table :items, title: "T", &cols
          filter :x, :search, placeholder: "p"
          form_field :f, input_type: :string
        end
        cm_new do
          step "s" do
            form_field :f, {input_type: :string}
          end
        end
      end
    RUBY
  end
end

RSpec.describe "CmAdmin::MissingArgument required kwargs" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::MissingArgument.new }

  it "flags importable missing required kwargs" do
    expect_offense(<<~RUBY)
      cm_admin do
        importable class_name: "X"
        ^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/MissingArgument: `importable` requires `importer_type:` — omitting raises ArgumentError at boot.
        importable
        ^^^^^^^^^^ CmAdmin/MissingArgument: `importable` requires `class_name:`, `importer_type:` — omitting raises ArgumentError at boot.
      end
    RUBY
  end

  it "accepts complete importable and kwsplat forms" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        importable class_name: "X", importer_type: :default_importer
        importable class_name: "X", importer_type: "custom_importer"
        importable **opts
      end
    RUBY
  end
end

RSpec.describe "CmAdmin::MissingArgument iterator scoping" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::MissingArgument.new }

  it "flags DSL calls inside eager iterator blocks" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          FIELDS.each do |f|
            column
            ^^^^^^ CmAdmin/MissingArgument: `column` accepts 1–2 positional argument(s); this call raises ArgumentError at boot.
          end
        end
      end
    RUBY
  end

  it "ignores calls inside lazy chains and deferred blocks" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          items.lazy.map { column }
          define_method(:x) { column }
          obj.instance_eval { column }
        end
      end
    RUBY
  end
end

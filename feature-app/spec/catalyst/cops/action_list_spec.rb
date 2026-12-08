require "spec_helper"
require "catalyst/cops/cops_helper"
require "tmpdir"

RSpec.describe RuboCop::Cop::Catalyst::ActionList do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  def offenses_for(model_source, concern_name = "thing")
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "#{concern_name}.rb"), model_source)
      source = <<~RUBY
        catalyst do
          actions only: [:index, :history]
        end
      RUBY
      inspect_source(source, File.join(dir, "concerns/catalyst/#{concern_name}.rb"))
    end
  end

  it "flags history without has_paper_trail" do
    expect(offenses_for("class Thing < ApplicationRecord\nend")).not_to be_empty
  end

  it "accepts history when the model declares it" do
    expect(offenses_for("class Thing < ApplicationRecord\n  has_paper_trail\nend")).to be_empty
  end

  it "accepts history inherited through an STI parent" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "attachment.rb"), "class Attachment < ApplicationRecord\n  has_paper_trail\nend")
      File.write(File.join(dir, "client_document.rb"), "class ClientDocument < Attachment\nend")
      offenses = inspect_source("catalyst do\n  actions only: [:history]\nend",
        File.join(dir, "concerns/catalyst/client_document.rb"))
      expect(offenses).to be_empty
    end
  end

  it "flags when the resolved parent lacks it" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "base_thing.rb"), "class BaseThing < ApplicationRecord\nend")
      File.write(File.join(dir, "thing.rb"), "class Thing < BaseThing\nend")
      offenses = inspect_source("catalyst do\n  actions only: [:history]\nend",
        File.join(dir, "concerns/catalyst/thing.rb"))
      expect(offenses).not_to be_empty
    end
  end

  it "warns on string action names in only:" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: ["index", "show"]
                       ^^^^^^^ Catalyst/ActionList: `actions only:` contains `"index"` — action names must be symbols; strings silently match nothing.
                                ^^^^^^ Catalyst/ActionList: `actions only:` contains `"show"` — action names must be symbols; strings silently match nothing.
      end
    RUBY
  end

  it "warns on unknown action names in only: and except:" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: %i[index histroy], except: %i[distory]
                               ^^^^^^^ Catalyst/ActionList: `actions only:` contains unknown action `:histroy` — it is silently dropped.
                                                    ^^^^^^^ Catalyst/ActionList: `actions except:` contains unknown action `:distory` — it is silently dropped.
      end
    RUBY
  end

  it "errors when an action block is declared before actions" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
        ^^^^^ Catalyst/ActionList: `index` looks up its `Action` at DSL time — `actions` must run first, or the lookup returns nil and `set_values` raises NoMethodError at boot.
        end
        actions only: %i[index show]
      end
    RUBY
  end

  it "errors when an action block is declared without actions at all" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
        ^^^^^ Catalyst/ActionList: `index` looks up its `Action` at DSL time — `actions` must run first, or the lookup returns nil and `set_values` raises NoMethodError at boot.
          column :x
        end
      end
    RUBY
  end

  it "does not flag actions declared before action blocks" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        icon_name "fa fa-x"
        actions only: %i[index show]
        index do
        end
      end
    RUBY
  end

  it "stays silent when the model file is missing or ancestry unresolvable" do
    Dir.mktmpdir do |dir|
      offenses = inspect_source("catalyst do\n  actions only: [:history]\nend",
        File.join(dir, "concerns/catalyst/missing_model.rb"))
      expect(offenses).to be_empty
    end
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "thing.rb"), "class Thing < External::Base\nend")
      offenses = inspect_source("catalyst do\n  actions only: [:history]\nend",
        File.join(dir, "concerns/catalyst/thing.rb"))
      expect(offenses).to be_empty
    end
  end

  it "warns on a non-array only: value" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: "index"
                      ^^^^^^^ Catalyst/ActionList: `actions only:` takes an array of symbols — a single `str` silently drops every action.
      end
    RUBY
  end

  it "warns on unknown mcp_actions names" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          custom_action name: :approve, display_type: :modal, verb: :post
        end
        mcp_actions only: %i[list approve bogus]
                                          ^^^^^ Catalyst/ActionList: `mcp_actions only:` contains `bogus`, which matches no standard or declared action — it is silently dropped.
      end
    RUBY
  end

  it "flags an action block wrapped in an if before actions" do
    expect_offense(<<~RUBY)
      catalyst do
        if flag
          index do
          ^^^^^ Catalyst/ActionList: `index` looks up its `Action` at DSL time — `actions` must run first, or the lookup returns nil and `set_values` raises NoMethodError at boot.
            column :x
          end
        end
        actions only: %i[index show]
      end
    RUBY
  end

  it "errors when only: excludes the looked-up action" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: %i[show]
        index do
        ^^^^^ Catalyst/ActionList: `index` is filtered out by the preceding `actions` — `Action.find_by` returns nil and `set_values` raises NoMethodError at boot.
        end
      end
    RUBY
  end

  it "errors when except: drops the looked-up action" do
    expect_offense(<<~RUBY)
      catalyst do
        actions except: %i[index]
        index do
        ^^^^^ Catalyst/ActionList: `index` is filtered out by the preceding `actions` — `Action.find_by` returns nil and `set_values` raises NoMethodError at boot.
        end
      end
    RUBY
  end

  it "errors when a bare only: symbol excludes the looked-up action" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: :show
        index do
        ^^^^^ Catalyst/ActionList: `index` is filtered out by the preceding `actions` — `Action.find_by` returns nil and `set_values` raises NoMethodError at boot.
        end
      end
    RUBY
  end

  it "does not flag when any preceding actions call includes the action" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: %i[show]
        actions only: %i[index]
        index do
        end
      end
    RUBY
  end

  it "does not flag a lookup when only: is empty — `.present?` skips filtering" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
        end
      end
    RUBY
  end

  it "errors when actions ran only in a different catalyst block" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: %i[index]
      end
      catalyst do
        index do
        ^^^^^ Catalyst/ActionList: `index` looks up its `Action` at DSL time — `actions` must run first, or the lookup returns nil and `set_values` raises NoMethodError at boot.
        end
      end
    RUBY
  end

  it "ignores nil/false only: values — `.present?` filters nothing" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: nil
        actions only: false
      end
    RUBY
  end

  it "flags a bare :history symbol without has_paper_trail" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "thing.rb"), "class Thing < ApplicationRecord\nend")
      offenses = inspect_source("catalyst do\n  actions only: :history\nend",
        File.join(dir, "concerns/catalyst/thing.rb"))
      expect(offenses).not_to be_empty
    end
  end

  it "errors on a non-array mcp_actions literal that crashes on to_sym" do
    expect_offense(<<~RUBY)
      catalyst do
        mcp_actions only: 5
                          ^ Catalyst/ActionList: `mcp_actions only:` is wrapped in `Array()` and each element is sent `to_sym` — a `int` raises NoMethodError at boot.
      end
    RUBY
  end

  it "warns on a bare mcp_actions symbol matching no action" do
    expect_offense(<<~RUBY)
      catalyst do
        mcp_actions only: :bogus
                          ^^^^^^ Catalyst/ActionList: `mcp_actions only:` contains `:bogus`, which matches no standard or declared action — it is silently dropped.
      end
    RUBY
  end

  it "accepts a bare mcp_actions symbol matching a standard action" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        mcp_actions only: :list
      end
    RUBY
  end
end

RSpec.describe "Catalyst::ActionList bare symbol and lookup ordering" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::ActionList.new }

  it "accepts a bare symbol for only:/except:" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: :index
        index do
        end
      end
    RUBY
  end

  it "does not flag dashboard declared before actions" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        dashboard :stats do
        end
        actions only: %i[index]
      end
    RUBY
  end
end

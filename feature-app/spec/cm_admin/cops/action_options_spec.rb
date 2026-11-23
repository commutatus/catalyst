require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::ActionOptions do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for an invalid display_type" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action name: "approve", display_type: :pop_up do
                                                     ^^^^^^^ CmAdmin/ActionOptions: Unknown `display_type` value `:pop_up`.
          record
        end
      end
    RUBY
  end

  it "registers an offense for an invalid verb" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action name: "approve", verb: :publish do
                                             ^^^^^^^^ CmAdmin/ActionOptions: Unknown `verb` value `:publish`.
          record
        end
      end
    RUBY
  end

  it "registers an offense for an invalid route_type" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action name: "approve", route_type: "one" do
                                                   ^^^^^ CmAdmin/ActionOptions: Unknown `route_type` value `"one"`.
          record
        end
      end
    RUBY
  end

  it "registers an offense when name is missing" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action display_name: "Approve" do
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/ActionOptions: `custom_action` requires a `name:` option.
          record
        end
      end
    RUBY
  end

  it "registers an offense for invalid bulk_action options" do
    expect_offense(<<~RUBY)
      cm_admin do
        bulk_action name: "approve", execution_mode: :together do
                                                     ^^^^^^^^^ CmAdmin/ActionOptions: Unknown `execution_mode` value `:together`.
          records
        end
      end
    RUBY
  end

  it "does not flag valid actions" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        custom_action name: "approve", display_name: "Approve", route_type: "member",
          verb: "patch", display_type: :modal, display_if: lambda(&:draft?) do
          record
        end

        bulk_action name: "publish", verb: :patch, display_type: :form_modal,
          execution_mode: :individual, alert_type: :banner do
          records
        end
      end
    RUBY
  end

  it "does not flag a missing name when options come from a splat" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        opts = {name: "approve"}
        custom_action(**opts)
      end
    RUBY
  end

  it "skips a literal pair that a trailing splat can override" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        opts = {display_type: :modal}
        custom_action name: "approve", display_type: :bogus, **opts
      end
    RUBY
  end

  it "flags a bad literal pair placed after the splat" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action **opts, display_type: :bogus
                                            ^^^^^^ CmAdmin/ActionOptions: Unknown `display_type` value `:bogus`.
      end
    RUBY
  end

  it "flags an explicit nil name as missing" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action name: nil, display_type: :modal
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/ActionOptions: `custom_action` requires a `name:` option.
      end
    RUBY
  end

  it "does not flag a missing name when options come from a splat" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        blk = -> { record }
        custom_action name: "approve", display_type: :modal, &blk
      end
    RUBY
  end
end

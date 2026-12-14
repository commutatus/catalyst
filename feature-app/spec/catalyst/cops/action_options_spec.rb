require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::ActionOptions do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for an invalid display_type" do
    expect_offense(<<~RUBY)
      catalyst do
        custom_action name: "approve", display_type: :pop_up do
                                                     ^^^^^^^ Catalyst/ActionOptions: Unknown `display_type` value `:pop_up`.
          record
        end
      end
    RUBY
  end

  it "registers an offense for an invalid verb" do
    expect_offense(<<~RUBY)
      catalyst do
        custom_action name: "approve", verb: :publish do
                                             ^^^^^^^^ Catalyst/ActionOptions: Unknown `verb` value `:publish`.
          record
        end
      end
    RUBY
  end

  it "registers an offense for an invalid route_type" do
    expect_offense(<<~RUBY)
      catalyst do
        custom_action name: "approve", route_type: "one" do
                                                   ^^^^^ Catalyst/ActionOptions: Unknown `route_type` value `"one"`.
          record
        end
      end
    RUBY
  end

  it "registers an offense for an explicit nil required option" do
    expect_offense(<<~RUBY)
      catalyst do
        custom_action name: nil, display_type: :modal, verb: :post
                            ^^^ Catalyst/ActionOptions: `name:` for `custom_action` can't be nil/false — the engine calls or validates it unconditionally.
      end
    RUBY
  end

  it "registers offenses for nil callable options the engine invokes unconditionally" do
    expect_offense(<<~RUBY)
      catalyst do
        custom_action name: :x, display_type: :modal, verb: :post, display_if: nil, success_message: nil
                                                                                                     ^^^ Catalyst/ActionOptions: `success_message:` for `custom_action` can't be nil/false — the engine calls or validates it unconditionally.
                                                                               ^^^ Catalyst/ActionOptions: `display_if:` for `custom_action` can't be nil/false — the engine calls or validates it unconditionally.
        bulk_action name: :x, display_type: :modal, error_message: nil
                                                                   ^^^ Catalyst/ActionOptions: `error_message:` for `bulk_action` can't be nil/false — the engine calls or validates it unconditionally.
      end
    RUBY
  end

  it "does not flag a missing name — MissingArgument's domain" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        custom_action display_name: "Approve" do
          record
        end
      end
    RUBY
  end

  it "warns on the deprecated icon_only display_type" do
    expect_offense(<<~RUBY)
      catalyst do
        bulk_action name: "x", display_type: :icon_only, verb: :post do
                                             ^^^^^^^^^^ Catalyst/ActionOptions: `display_type: :icon_only` is deprecated.
          records
        end
      end
    RUBY
  end

  it "registers an offense for invalid bulk_action options" do
    expect_offense(<<~RUBY)
      catalyst do
        bulk_action name: "approve", execution_mode: :together do
                                                     ^^^^^^^^^ Catalyst/ActionOptions: Unknown `execution_mode` value `:together`.
          records
        end
      end
    RUBY
  end

  it "does not flag valid actions" do
    expect_no_offenses(<<~RUBY)
      catalyst do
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
      catalyst do
        opts = {name: "approve"}
        custom_action(**opts)
      end
    RUBY
  end

  it "skips a literal pair that a trailing splat can override" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        opts = {display_type: :modal}
        custom_action name: "approve", display_type: :bogus, **opts
      end
    RUBY
  end

  it "flags a bad literal pair placed after the splat" do
    expect_offense(<<~RUBY)
      catalyst do
        custom_action **opts, display_type: :bogus
                                            ^^^^^^ Catalyst/ActionOptions: Unknown `display_type` value `:bogus`.
      end
    RUBY
  end

  it "does not flag a missing name when options come from a splat" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        blk = -> { record }
        custom_action name: "approve", display_type: :modal, &blk
      end
    RUBY
  end
end

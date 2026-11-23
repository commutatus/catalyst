require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::BlockContext do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for step outside cm_new/cm_edit" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          step "Details" do
          ^^^^ CmAdmin/BlockContext: `step` blocks can only be used inside `cm_new` or `cm_edit`.
            cm_section "x" do
            end
          end
        end
      end
    RUBY
  end

  it "registers an offense for form outside custom_action/bulk_action" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          form do
          ^^^^ CmAdmin/BlockContext: `form` blocks can only be used inside `custom_action` or `bulk_action`.
          end
        end
      end
    RUBY
  end

  it "registers an offense for a form-type action without a form block" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action name: "assign", display_type: :form_modal do
        ^^^^^^^^^^^^^ CmAdmin/BlockContext: A `display_type: :form_modal` action requires a `form` block.
          on_submit do
            record
          end
        end
      end
    RUBY
  end

  it "registers an offense for a blockless form-type action" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action name: "assign", display_type: :form_modal
        ^^^^^^^^^^^^^ CmAdmin/BlockContext: A `display_type: :form_modal` action requires a `form` block.
      end
    RUBY
  end

  it "does not flag correctly nested blocks" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_new do
          step "Details" do
            cm_section "x" do
              form_field :name
            end
          end
        end

        custom_action name: "assign", display_type: :form_modal do
          form do
            cm_section "" do
              form_field :user_id
            end
          end
          on_submit do
            record
          end
        end
      end
    RUBY
  end

  it "flags a step nested inside cm_section inside cm_new" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          cm_section "x" do
            step "s" do
            ^^^^ CmAdmin/BlockContext: `step` blocks can only be used inside `cm_new` or `cm_edit`.
            end
          end
        end
      end
    RUBY
  end

  it "does not count a form nested inside cm_section toward the required form block" do
    expect_offense(<<~RUBY)
      cm_admin do
        custom_action name: "a", display_type: :form_modal do
        ^^^^^^^^^^^^^ CmAdmin/BlockContext: A `display_type: :form_modal` action requires a `form` block.
          cm_section "x" do
            form do
            ^^^^ CmAdmin/BlockContext: `form` blocks can only be used inside `custom_action` or `bulk_action`.
            end
          end
        end
      end
    RUBY
  end
end

RSpec.describe "CmAdmin::BlockContext on_submit placement" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::BlockContext.new }

  it "flags on_submit outside custom_action/bulk_action" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          on_submit do
          ^^^^^^^^^ CmAdmin/BlockContext: `on_submit` is only defined inside a form-type `custom_action`/`bulk_action` block.
            x = 1
          end
        end
      end
    RUBY
  end

  it "accepts on_submit inside a form-type custom_action" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        custom_action name: :x, display_type: :form_modal do
          form do
            cm_section "s" do
              form_field :f
            end
          end
          on_submit do
            x = 1
          end
        end
      end
    RUBY
  end
end

RSpec.describe "CmAdmin::BlockContext step name" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::BlockContext.new }

  it "flags a blank step name" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          step "" do
               ^^ CmAdmin/BlockContext: `step` requires a non-blank name.
            form_field :name
          end
        end
      end
    RUBY
  end

  it "flags a whitespace-only step name" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          step " " do
               ^^^ CmAdmin/BlockContext: `step` requires a non-blank name.
            form_field :name
          end
        end
      end
    RUBY
  end
end

RSpec.describe "CmAdmin::BlockContext dead blocks" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::BlockContext.new }

  it "warns on a block given to a blockless leaf method" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          field :email do
          ^^^^^ CmAdmin/BlockContext: `field` does not accept a block — it is silently dropped at boot.
            x = 1
          end
        end
      end
    RUBY
  end
end

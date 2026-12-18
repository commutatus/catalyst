require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::BlockContext do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for step outside new/edit" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          step "Details" do
          ^^^^ Catalyst/BlockContext: `step` can only be used inside `new` or `edit`.
            section "x" do
            end
          end
        end
      end
    RUBY
  end

  it "registers an offense for form outside custom_action/bulk_action" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          form do
          ^^^^ Catalyst/BlockContext: `form` can only be used inside `custom_action` or `bulk_action`.
          end
        end
      end
    RUBY
  end

  it "registers an offense for a form-type action without a form block" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          custom_action name: "assign", display_type: :form_modal, verb: :post do
          ^^^^^^^^^^^^^ Catalyst/BlockContext: A `display_type: :form_modal` action requires a `form` block.
            on_submit do
              record
            end
          end
        end
      end
    RUBY
  end

  it "registers an offense for a blockless form-type action" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          custom_action name: "assign", display_type: :form_modal, verb: :post
          ^^^^^^^^^^^^^ Catalyst/BlockContext: A `display_type: :form_modal` action requires a `form` block.
        end
      end
    RUBY
  end

  it "does not flag correctly nested blocks" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        new do
          step "Details" do
            section "x" do
              form_field :name
            end
          end
        end

        index do
          custom_action name: "assign", display_type: :form_modal, verb: :post do
            form do
              section "" do
                form_field :user_id
              end
            end
            on_submit do
              record
            end
          end
        end
      end
    RUBY
  end

  it "flags a step nested inside section inside new" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          section "x" do
            step "s" do
            ^^^^ Catalyst/BlockContext: `step` can only be used inside `new` or `edit`.
            end
          end
        end
      end
    RUBY
  end

  it "flags a custom_action directly under catalyst do with no preceding action block" do
    expect_offense(<<~RUBY)
      catalyst do
        custom_action name: "assign", display_type: :modal, verb: :post do
        ^^^^^^^^^^^^^ Catalyst/BlockContext: `custom_action` reads the current action — no preceding action block leaves it nil, crashing at boot.
        end
      end
    RUBY
  end

  it "accepts a top-level custom_action after an action block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
        end
        custom_action name: "assign", display_type: :modal, verb: :post do
        end
      end
    RUBY
  end

  it "accepts form fields inside a state machine transition" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        state_machine :status, initial: :draft do
          transition :rejected, from: :submitted, method: :reject do
            form_field :rejection_comment, input_type: :text, is_required: true
          end
        end
      end
    RUBY
  end

  it "flags a form field directly inside a state machine" do
    expect_offense(<<~RUBY)
      catalyst do
        state_machine :status, initial: :draft do
          form_field :rejection_comment
          ^^^^^^^^^^ Catalyst/BlockContext: `form_field` can only be used inside `section`, `show_section`, `nested_form_section`, `row`, `nested_form_field` or `transition`.
        end
      end
    RUBY
  end

  it "flags field outside a section/row context" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          field :title
          ^^^^^ Catalyst/BlockContext: `field` can only be used inside `section`, `show_section`, `nested_form_section`, `row`, `nested_form_field` or `transition`.
        end
      end
    RUBY
  end

  it "warns on an action-scoped helper used at the top level" do
    expect_offense(<<~RUBY)
      catalyst do
        page_title "Posts"
        ^^^^^^^^^^ Catalyst/BlockContext: `page_title` at the top level of `catalyst do` silently attaches to an unintended action or is ignored — declare it inside the action block it belongs to.
      end
    RUBY
  end

  it "warns on a column used outside index/tab/table" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          column :title
          ^^^^^^ Catalyst/BlockContext: `column` inside `new` silently attaches to an unintended action or is ignored — declare it inside the action block it belongs to.
        end
      end
    RUBY
  end

  it "does not flag action-scoped helpers inside an action block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          page_title "Roles"
          page_description "All roles"
          title_icon icon_name: "fa fa-info", url: "x", tooltip: "t"
          scope_list [:all]
          eager_load_associations [:posts]
          kanban_view :status
        end
      end
    RUBY
  end

  it "does not count a form nested inside section toward the required form block" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          custom_action name: "a", display_type: :form_modal, verb: :post do
          ^^^^^^^^^^^^^ Catalyst/BlockContext: A `display_type: :form_modal` action requires a `form` block.
            section "x" do
              form do
              ^^^^ Catalyst/BlockContext: `form` can only be used inside `custom_action` or `bulk_action`.
              end
            end
          end
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::BlockContext on_submit placement" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::BlockContext.new }

  it "flags on_submit outside custom_action/bulk_action" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          on_submit do
          ^^^^^^^^^ Catalyst/BlockContext: `on_submit` can only be used inside `custom_action`, `bulk_action` or `form`.
            x = 1
          end
        end
      end
    RUBY
  end

  it "flags on_submit on a non-form custom_action" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          custom_action name: :x, display_type: :modal, verb: :post do
            on_submit do
            ^^^^^^^^^ Catalyst/BlockContext: `on_submit` is only defined when the action's `display_type` is a form type.
              x = 1
            end
          end
        end
      end
    RUBY
  end

  it "accepts on_submit inside a form-type custom_action" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          custom_action name: :x, display_type: :form_modal, verb: :post do
            form do
              section "s" do
                form_field :f
              end
            end
            on_submit do
              x = 1
            end
          end
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::BlockContext step name" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::BlockContext.new }

  it "flags a blank step name" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          step "" do
               ^^ Catalyst/BlockContext: `step` requires a non-blank name.
            section "s" do
              form_field :name
            end
          end
        end
      end
    RUBY
  end

  it "flags a whitespace-only step name" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          step " " do
               ^^^ Catalyst/BlockContext: `step` requires a non-blank name.
            section "s" do
              form_field :name
            end
          end
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::BlockContext dead blocks" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::BlockContext.new }

  it "warns on a block given to a blockless leaf method" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          section "x" do
            field :email do
            ^^^^^ Catalyst/BlockContext: `field` does not accept a block — it is silently dropped at boot.
              x = 1
            end
          end
        end
      end
    RUBY
  end

  it "warns on a block given to destroy" do
    expect_offense(<<~RUBY)
      catalyst do
        destroy display_name: "Remove" do
        ^^^^^^^ Catalyst/BlockContext: `destroy` does not accept a block — it is silently dropped at boot.
          x = 1
        end
      end
    RUBY
  end

  it "errors on a Model-only method inside an entity block" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          section "s" do
            column :title
            ^^^^^^ Catalyst/BlockContext: `column` is not defined on the object `section` evaluates on — it raises NoMethodError at boot.
          end
        end
      end
    RUBY
  end

  it "errors on a blockless index call" do
    expect_offense(<<~RUBY)
      catalyst do
        index
        ^^^^^ Catalyst/BlockContext: `index` requires a block — the engine yields unconditionally and raises LocalJumpError at boot.
      end
    RUBY
  end

  it "errors when a form-type action lacks on_submit" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          custom_action name: :x, display_type: :form_modal, verb: :post do
          ^^^^^^^^^^^^^ Catalyst/BlockContext: A `display_type: :form_modal` action requires an `on_submit` block — its code crashes when submitted.
            form do
              section "s" do
                form_field :y
              end
            end
          end
        end
      end
    RUBY
  end

  it "still flags DSL calls nested inside eager iterators" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          %i[a b].each_key do |k|
            column :title
            ^^^^^^ Catalyst/BlockContext: `column` inside `new` silently attaches to an unintended action or is ignored — declare it inside the action block it belongs to.
          end
        end
      end
    RUBY
  end

  it "allows a top-level custom_action after an if-wrapped action block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        if flag
          index do
            column :title
          end
        end
        custom_action name: :x, display_type: :page, verb: :get
      end
    RUBY
  end

  it "errors on sort inside an entity block" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          section "s" do
            sort column: :name
            ^^^^ Catalyst/BlockContext: `sort` can only be used inside the top level of `catalyst do`, `on_submit`, `action_group`, `index`, `show`, `new`, `edit`, `dashboard`, `tab`, `step`, `custom_action`, `bulk_action`, `form`, `importable` or `table`.
          end
        end
      end
    RUBY
  end

  it "allows a top-level custom_action after an action block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :title
        end
        custom_action name: :x, display_type: :page, verb: :get
      end
    RUBY
  end
end

RSpec.describe "Catalyst::BlockContext nested form and warning contexts" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::BlockContext.new }

  it "allows on_submit nested inside the action's form block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          custom_action name: :x, display_type: :form_modal, verb: :post do
            form do
              section "s" do
                form_field :name
              end
              on_submit do
                record
              end
            end
          end
        end
      end
    RUBY
  end

  it "allows nested_form_section inside a section" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        new do
          section "outer" do
            nested_form_section "inner" do
              form_field :name
            end
          end
        end
      end
    RUBY
  end

  it "allows section methods inside nested_form_field" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        new do
          section "s" do
            nested_form_field :items do
              alert_box header: "x"
              row do
                field :name
              end
              nested_form_section "n" do
                form_field :other
              end
            end
          end
        end
      end
    RUBY
  end

  it "does not warn on a non-form custom_action inside dashboard — it does not repoint @current_action" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        dashboard :stats do
          custom_action name: :x, display_type: :modal, verb: :post
          page_title "Stats"
        end
      end
    RUBY
  end

  it "warns when a form-type custom_action with followers is nested inside dashboard" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        dashboard :stats do
          custom_action name: :x, display_type: :form_modal, verb: :post do
          ^^^^^^^^^^^^^ Catalyst/BlockContext: `custom_action` leaves `@current_action` pointing at its own action — calls after it inside `dashboard` attach to `custom_action`, not `dashboard`.
            form do
            end
            on_submit do
              record
            end
          end
          page_title "Stats"
        end
      end
    RUBY
  end

  it "allows a terminal custom_action inside dashboard" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        dashboard :stats do
          custom_action name: :x, display_type: :modal, verb: :post
        end
      end
    RUBY
  end

  it "warns on an if-wrapped form-type custom_action when the if has siblings" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          if flag
            custom_action name: :x, display_type: :form_modal, verb: :post do
            ^^^^^^^^^^^^^ Catalyst/BlockContext: `custom_action` leaves `@current_action` pointing at its own action — calls after it inside `index` attach to `custom_action`, not `index`.
              form do
              end
              on_submit do
                record
              end
            end
          end
          column :name
        end
      end
    RUBY
  end

  it "does not warn on an if-wrapped non-form custom_action — the slot is untouched" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          if flag
            custom_action name: :x, display_type: :modal, verb: :post
          end
          column :name
        end
      end
    RUBY
  end

  it "errors on tab inside an entity block" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        show do
          section "s" do
            tab :x, "act"
            ^^^ Catalyst/BlockContext: `tab` can only be used inside the top level of `catalyst do`, `on_submit`, `action_group`, `index`, `show`, `new`, `edit`, `dashboard`, `tab`, `step`, `custom_action`, `bulk_action`, `form` or `importable`.
          end
        end
      end
    RUBY
  end

  it "warns on a named-action tab followed by routed calls" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        show do
          tab "Extra", "extra_tab"
          ^^^ Catalyst/BlockContext: `tab` leaves `@current_action` pointing at its own action — calls after it inside `show` attach to `tab`, not `show`.
          section "Details" do
          end
        end
      end
    RUBY
  end

  it "allows a blank-action tab followed by routed calls inside show" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        show do
          tab "Details", ""
          section "More" do
          end
        end
      end
    RUBY
  end

  it "warns on a blank-action tab followed by routed calls outside show" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          tab "Details", ""
          ^^^ Catalyst/BlockContext: `tab` leaves `@current_action` pointing at its own action — calls after it inside `index` attach to `tab`, not `index`.
          column :name
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::BlockContext top-level registration and nested actions" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::BlockContext.new }

  it "allows a top-level bulk_action — it never reads @current_action" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        bulk_action name: :approve, display_type: :modal, verb: :post do
          records
        end
      end
    RUBY
  end

  it "warns when a top-level form_modal bulk_action has routed followers" do
    expect_offense(<<~RUBY)
      catalyst do
        bulk_action name: :approve, display_type: :form_modal, verb: :post do
        ^^^^^^^^^^^ Catalyst/BlockContext: `bulk_action` leaves `@current_action` pointing at its own action — calls after it at the top level of `catalyst do` attach to `bulk_action`, not the enclosing action.
          form do
          end
          on_submit do
            records
          end
        end
        page_title "x"
        ^^^^^^^^^^ Catalyst/BlockContext: `page_title` at the top level of `catalyst do` silently attaches to an unintended action or is ignored — declare it inside the action block it belongs to.
      end
    RUBY
  end

  it "warns when a bulk_action is nested inside action_group — the group is silently dropped" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          action_group "g" do
            bulk_action name: :x, display_type: :modal do
            ^^^^^^^^^^^ Catalyst/BlockContext: `bulk_action` inside `action_group` silently attaches to an unintended action or is ignored — declare it inside the action block it belongs to.
              records
            end
          end
        end
      end
    RUBY
  end

  it "errors on a custom_action inside a top-level action_group with no preceding action" do
    expect_offense(<<~RUBY)
      catalyst do
        action_group "g" do
          custom_action name: :x, display_type: :modal, verb: :post do
          ^^^^^^^^^^^^^ Catalyst/BlockContext: `custom_action` reads the current action — no preceding action block leaves it nil, crashing at boot.
            record
          end
        end
      end
    RUBY
  end

  it "accepts a custom_action inside action_group after an action block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
        end
        action_group "g" do
          custom_action name: :x, display_type: :modal, verb: :post do
            record
          end
        end
      end
    RUBY
  end

  it "accepts a custom_action inside action_group inside an action block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          action_group "g" do
            custom_action name: :x, display_type: :modal, verb: :post do
              record
            end
          end
        end
      end
    RUBY
  end

  it "warns when an action block nested in another has routed followers" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        show do
          index do
          ^^^^^ Catalyst/BlockContext: `index` leaves `@current_action` pointing at its own action — calls after it inside `show` attach to `index`, not `show`.
          end
          section "s" do
          end
        end
      end
    RUBY
  end

  it "allows a terminal nested action block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        show do
          index do
          end
        end
      end
    RUBY
  end

  it "allows index nested inside index — the same action resolves and cannot misroute" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          index do
          end
          column :name
        end
      end
    RUBY
  end

  it "errors on an action block inside an entity block" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          section "s" do
            show do
            ^^^^ Catalyst/BlockContext: `show` can only be used inside the top level of `catalyst do`.
            end
          end
        end
      end
    RUBY
  end

  it "errors on form nested inside form — the double restore corrupts @current_action" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          custom_action name: :x, display_type: :form_modal, verb: :post do
            form do
              form do
              ^^^^ Catalyst/BlockContext: `form` can only be used inside `custom_action` or `bulk_action`.
              end
            end
            on_submit do
              record
            end
          end
        end
      end
    RUBY
  end

  it "errors on actions inside an entity block" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          section "s" do
            actions only: %i[show]
            ^^^^^^^ Catalyst/BlockContext: `actions` can only be used inside the top level of `catalyst do`, `on_submit`, `action_group`, `index`, `show`, `new`, `edit`, `dashboard`, `tab`, `step`, `custom_action`, `bulk_action`, `form` or `importable`.
          end
        end
      end
    RUBY
  end
end

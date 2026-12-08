require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::DuplicateDeclaration do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a duplicated column in index" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :status
          column :status, field_type: :badge
                 ^^^^^^^ Catalyst/DuplicateDeclaration: `column` `status` is already declared for `index` — the later declaration is silently dropped.
        end
      end
    RUBY
  end

  it "does not flag a symbol followed by a string positional — `Symbol == String` never dedups" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :status
          column "status"
        end
      end
    RUBY
  end

  it "flags a string positional followed by a symbol — the stored name is compared with `.to_sym`" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column "status"
          column :status
                 ^^^^^^^ Catalyst/DuplicateDeclaration: `column` `status` is already declared for `index` — the later declaration is silently dropped.
        end
      end
    RUBY
  end

  it "registers an offense for a duplicated filter" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          filter :status, :single_select
          filter :status, :multi_select
                 ^^^^^^^ Catalyst/DuplicateDeclaration: `filter` `status` is already declared in this block.
        end
      end
    RUBY
  end

  it "registers an offense for a duplicated field in a section" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          section "Details" do
            field :name
            field :name
                  ^^^^^ Catalyst/DuplicateDeclaration: `field` `name` is already declared in this block.
          end
        end
      end
    RUBY
  end

  it "does not flag the same name in different blocks" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
          section "a" do
            field :status
          end
          section "b" do
            field :status
          end
        end
        new do
          step "s" do
            section "x" do
              form_field :status
            end
          end
        end
      end
    RUBY
  end

  it "does not flag duplicated names across separate action blocks" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :status
        end
        new do
          section "x" do
            form_field :status
          end
        end
      end
    RUBY
  end

  it "does not flag the same name in mutually exclusive branches" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        new do
          section "Job", dynamic_fields: ->(obj, assoc) {
            if obj.job.present?
              form_field :job_id, input_type: :hidden
            else
              form_field :job_id, input_type: :single_select
            end
          } do
          end
        end
      end
    RUBY
  end

  it "flags duplicates inside a dynamic_fields lambda" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          section "x", dynamic_fields: ->(record) {
            form_field :job_id
            form_field :job_id
                       ^^^^^^^ Catalyst/DuplicateDeclaration: `form_field` `job_id` is already declared in this block.
          } do
          end
        end
      end
    RUBY
  end

  it "does not flag method calls inside on_submit handlers" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        custom_action name: :import, display_type: :form_modal do
          form do
            form_field :file
          end
          on_submit do
            field :job_id
            field :job_id
          end
        end
      end
    RUBY
  end

  it "does not flag structurally identical sends on different branches" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        new do
          section "x" do
            if obj.active?
              form_field :job_id
            else
              form_field :job_id
            end
          end
        end
      end
    RUBY
  end

  it "flags duplicates within the same branch" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          section "x" do
            if obj.active?
              form_field :job_id
              form_field :job_id
                         ^^^^^^^ Catalyst/DuplicateDeclaration: `form_field` `job_id` is already declared in this block.
            end
          end
        end
      end
    RUBY
  end

  it "skips non-literal names" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column FIELD_NAME
          column FIELD_NAME
        end
      end
    RUBY
  end
  it "does not flag same-name fields with different association_name" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
          section "x" do
            field :full_name, field_type: :association, association_name: :student
            field :full_name, field_type: :association, association_name: :coach
          end
        end
      end
    RUBY
  end

  it "flags same-name fields with the same association_name" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          section "x" do
            field :full_name, field_type: :association, association_name: :coach
            field :full_name, field_type: :association, association_name: :coach
                  ^^^^^^^^^^ Catalyst/DuplicateDeclaration: `field` `full_name` is already declared in this block.
          end
        end
      end
    RUBY
  end

  it "skips same-name fields when association_name is dynamic" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
          section "x" do
            field :full_name, field_type: :association, association_name: ASSOC
            field :full_name, field_type: :association, association_name: :coach
          end
        end
      end
    RUBY
  end

  it "skips same-name fields when field_type is omitted but association_name is present" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
          section "x" do
            field :full_name, association_name: :student
            field :full_name, association_name: :coach
          end
        end
      end
    RUBY
  end

  it "flags a column duplicated across separate index blocks" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :status
        end
        index do
          column :status
                 ^^^^^^^ Catalyst/DuplicateDeclaration: `column` `status` is already declared for `index` — the later declaration is silently dropped.
        end
      end
    RUBY
  end

  it "does not dedup on the new call's field_name option — runtime compares it to the positional arg" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :a, field_name: :shared
          column :b, field_name: :shared
        end
      end
    RUBY
  end

  it "dedups when a stored field_name option matches the new call's positional" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :a, field_name: :shared
          column :shared
                 ^^^^^^^ Catalyst/DuplicateDeclaration: `column` `shared` is already declared for `index` — the later declaration is silently dropped.
        end
      end
    RUBY
  end

  it "drops a repeat of the positional name even when the new call remaps field_name" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :a
          column :a, field_name: :b
                 ^^ Catalyst/DuplicateDeclaration: `column` `a` is already declared for `index` — the later declaration is silently dropped.
        end
      end
    RUBY
  end

  it "allows same-name association columns with different association_name" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :name, field_type: :association, association_name: :coach
          column :name, field_type: :association, association_name: :student
        end
      end
    RUBY
  end

  it "flags same-name association columns sharing association_name" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :name, field_type: :association, association_name: :coach
          column :name, field_type: :association, association_name: :coach
                 ^^^^^ Catalyst/DuplicateDeclaration: `column` `name` is already declared for `index` — the later declaration is silently dropped.
        end
      end
    RUBY
  end

  it "flags a plain column followed by an unnamed association column on the same field" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :name
          column :name, field_type: :association
                 ^^^^^ Catalyst/DuplicateDeclaration: `column` `name` is already declared for `index` — the later declaration is silently dropped.
        end
      end
    RUBY
  end

  it "treats columns on different conditional arms as distinct" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          if flag
            column :status
          else
            column :status
          end
        end
      end
    RUBY
  end

  it "flags a column inside an if-arm colliding with a column after the if" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          if flag
            column :status
          end
          column :status
                 ^^^^^^^ Catalyst/DuplicateDeclaration: `column` `status` is already declared for `index` — the later declaration is silently dropped.
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::DuplicateDeclaration non-literal field_name" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::DuplicateDeclaration.new }

  it "does not dedup against a non-literal field_name" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          column :a, field_name: helper_name
          column :a
        end
      end
    RUBY
  end
end

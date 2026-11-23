require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::FieldType do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for an unknown field_type on column" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :status, field_type: :badeg
                                      ^^^^^^ CmAdmin/FieldType: Unknown field type `:badeg`.
        end
      end
    RUBY
  end

  it "registers an offense for an unknown field_type on field" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          field :price, field_type: :moneyyyy
                                    ^^^^^^^^^ CmAdmin/FieldType: Unknown field type `:moneyyyy`.
        end
      end
    RUBY
  end

  it "requires association options for field_type :association" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          field :short_code, field_type: :association, association_name: "currency"
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/FieldType: `field_type: :association` requires `association_type:`.
        end
      end
    RUBY
  end

  it "does not flag valid field types or missing options" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          column :status, field_type: :badge
          column :email
          column :kind, field_type: KIND_TYPE
        end
        cm_show do
          field :short_code, field_type: :association,
            association_name: "currency", association_type: "belongs_to"
        end
      end
    RUBY
  end

  it "ignores column calls outside a cm_admin block" do
    expect_no_offenses(<<~RUBY)
      column :status, field_type: :badeg
    RUBY
  end
end

RSpec.describe "CmAdmin::FieldType association shape checks" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::FieldType.new }

  it "flags an explicit nil association_name" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          field :short_code, field_type: :association, association_name: nil, association_type: :belongs_to
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/FieldType: `field_type: :association` requires `association_name:`.
        end
      end
    RUBY
  end

  it "flags a scalar field_name with association_type :polymorphic" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          field :tagable, field_type: :association, association_name: :tagable, association_type: :polymorphic
                ^^^^^^^^ CmAdmin/FieldType: `association_type: :polymorphic` requires an array-of-hash field name.
        end
      end
    RUBY
  end

  it "flags an array field_name with association_type :belongs_to" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          field %i[users name], field_type: :association, association_name: :user, association_type: :belongs_to
                ^^^^^^^^^^^^^^ CmAdmin/FieldType: `association_type: belongs_to` requires a String or Symbol field name.
        end
      end
    RUBY
  end

  it "does not flag an array-of-hash polymorphic field" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_show do
          field [{users: :name}], field_type: :association,
            association_name: :user, association_type: :polymorphic
        end
      end
    RUBY
  end
end

RSpec.describe "CmAdmin::FieldType association shape via field_name option" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::FieldType.new }

  it "accepts polymorphic with an array-of-hash field_name option" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_show do
          cm_section "s" do
            field :loc, field_type: :association, association_name: "a",
                        association_type: "polymorphic",
                        field_name: [{ company: :name }, { branch: :name }]
          end
        end
      end
    RUBY
  end

  it "flags polymorphic with a scalar effective field_name" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          cm_section "s" do
            field :loc, field_type: :association, association_name: "a",
                  ^^^^ CmAdmin/FieldType: `association_type: :polymorphic` requires an array-of-hash field name.
                        association_type: :polymorphic
          end
        end
      end
    RUBY
  end

  it "skips non-literal field names" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_show do
          cm_section "s" do
            field SOME_CONST, field_type: :association, association_name: "a",
                              association_type: :belongs_to
            field :loc, field_type: :association, association_name: "a",
                        association_type: :polymorphic, field_name: FIELDS
          end
        end
      end
    RUBY
  end
end

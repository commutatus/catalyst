require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::FieldType do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for an unknown field_type on column" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :status, field_type: :badeg
                                      ^^^^^^ Catalyst/FieldType: Unknown field type `:badeg`.
        end
      end
    RUBY
  end

  it "registers an offense for an unknown field_type on field" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          field :price, field_type: :moneyyyy
                                    ^^^^^^^^^ Catalyst/FieldType: Unknown field type `:moneyyyy`.
        end
      end
    RUBY
  end

  it "requires association options for field_type :association" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          field :short_code, field_type: :association, association_name: "currency"
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/FieldType: `field_type: :association` requires `association_type:`.
        end
      end
    RUBY
  end

  it "does not flag valid field types or missing options" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :status, field_type: :badge
          column :email
          column :kind, field_type: KIND_TYPE
        end
        show do
          field :short_code, field_type: :association,
            association_name: "currency", association_type: "belongs_to"
        end
      end
    RUBY
  end

  it "ignores column calls outside a catalyst block" do
    expect_no_offenses(<<~RUBY)
      column :status, field_type: :badeg
    RUBY
  end
end

RSpec.describe "Catalyst::FieldType association shape checks" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::FieldType.new }

  it "flags an explicit nil association_name" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          field :short_code, field_type: :association, association_name: nil, association_type: :belongs_to
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/FieldType: `field_type: :association` requires `association_name:`.
        end
      end
    RUBY
  end

  it "flags a scalar field_name with association_type :polymorphic" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          field :tagable, field_type: :association, association_name: :tagable, association_type: :polymorphic
                ^^^^^^^^ Catalyst/FieldType: `association_type: :polymorphic` requires an array-of-hash field name.
        end
      end
    RUBY
  end

  it "flags an array field_name with association_type :belongs_to" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          field %i[users name], field_type: :association, association_name: :user, association_type: :belongs_to
                ^^^^^^^^^^^^^^ Catalyst/FieldType: `association_type: belongs_to` requires a String or Symbol field name.
        end
      end
    RUBY
  end

  it "does not flag an array-of-hash polymorphic field" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
          field [{users: :name}], field_type: :association,
            association_name: :user, association_type: :polymorphic
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::FieldType association shape via field_name option" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::FieldType.new }

  it "accepts polymorphic with an array-of-hash field_name option" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
          section "s" do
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
      catalyst do
        show do
          section "s" do
            field :loc, field_type: :association, association_name: "a",
                  ^^^^ Catalyst/FieldType: `association_type: :polymorphic` requires an array-of-hash field name.
                        association_type: :polymorphic
          end
        end
      end
    RUBY
  end

  it "skips non-literal field names" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
          section "s" do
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

RSpec.describe "Catalyst::FieldType nil literal" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::FieldType.new }

  it "does not flag field_type: nil — the send-loop skips nil" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          column :name, field_type: nil
        end
      end
    RUBY
  end
end

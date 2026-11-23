require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::ColumnConstraints do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for card_image combined with card_footer" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :avatar, card_image: true, card_footer: true
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/ColumnConstraints: `card_image` can't be combined with `card_footer` on the same column.
        end
      end
    RUBY
  end

  it "registers an offense for card_image on a non-image column" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :status, field_type: :badge, card_image: true
                                      ^^^^^^ CmAdmin/ColumnConstraints: `card_image` requires `field_type: :image`.
        end
      end
    RUBY
  end

  it "registers an offense for card_image on a string image field_type" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :status, field_type: "image", card_image: true
                                      ^^^^^^^ CmAdmin/ColumnConstraints: `card_image` requires `field_type: :image`.
        end
      end
    RUBY
  end

  it "registers an offense for card_title combined with card_image" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :name, field_type: :image, card_image: true, card_title: true
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/ColumnConstraints: `card_title` can't be combined with `card_image` or `card_footer`.
        end
      end
    RUBY
  end

  it "registers an offense for a second lockable column" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :id, lockable: true
          column :name, lockable: true
                                  ^^^^ CmAdmin/ColumnConstraints: Only one column can be `lockable` in a table.
        end
      end
    RUBY
  end

  it "registers an offense for a third card_footer column" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :a, card_footer: true
          column :b, card_footer: true
          column :c, card_footer: true
                                  ^^^^ CmAdmin/ColumnConstraints: Only two columns can be `card_footer` in a card view.
        end
      end
    RUBY
  end

  it "does not count card options outside cm_index" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_show do
          tab :items, "" do
            column :a, lockable: true
            column :b, lockable: true
          end
        end
      end
    RUBY
  end

  it "does not count falsy or dynamic option values" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          column :a, lockable: false
          column :b, lockable: true
          column :c, lockable: LOCKED
          column :d, lockable: computed_lockable?
        end
      end
    RUBY
  end

  it "does not flag valid card view columns" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index(view_type: :card) do
          column :avatar, field_type: :image, card_image: true
          column :name, card_title: true
          column :a, card_footer: true
          column :b, card_footer: true
          column :id, lockable: true
        end
      end
    RUBY
  end

  it "counts limited options across multiple cm_index blocks" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :a, card_image: true
        end
        cm_index do
          column :b, card_image: true
                                 ^^^^ CmAdmin/ColumnConstraints: Only one column can be `card_image` in a table.
        end
      end
    RUBY
  end

  it "does not count columns inside a nested tab block" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index do
          column :a, card_image: true
          tab :extra, :extra do
            column :b, card_image: true
          end
        end
      end
    RUBY
  end

  it "handles a brace-block cm_index with a numbered param" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_index { column :a, card_image: _1 }
      end
    RUBY
  end
end

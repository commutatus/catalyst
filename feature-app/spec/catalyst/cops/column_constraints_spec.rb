require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::ColumnConstraints do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for card_image combined with card_footer" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :avatar, card_image: true, card_footer: true
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/ColumnConstraints: `card_image` can't be combined with `card_footer` on the same column.
        end
      end
    RUBY
  end

  it "registers an offense for card_image on a non-image column" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :status, field_type: :badge, card_image: true
                                      ^^^^^^ Catalyst/ColumnConstraints: `card_image` requires `field_type: :image`.
        end
      end
    RUBY
  end

  it "registers an offense for card_image on a string image field_type" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :status, field_type: "image", card_image: true
                                      ^^^^^^^ Catalyst/ColumnConstraints: `card_image` requires `field_type: :image`.
        end
      end
    RUBY
  end

  it "registers an offense for card_title combined with card_image" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :name, field_type: :image, card_image: true, card_title: true
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/ColumnConstraints: `card_title` can't be combined with `card_image` or `card_footer`.
        end
      end
    RUBY
  end

  it "registers an offense for a second lockable column" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :id, lockable: true
          column :name, lockable: true
                                  ^^^^ Catalyst/ColumnConstraints: Only one column can be `lockable` in a table.
        end
      end
    RUBY
  end

  it "registers an offense for a third card_footer column" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :a, card_footer: true
          column :b, card_footer: true
          column :c, card_footer: true
                                  ^^^^ Catalyst/ColumnConstraints: Only two columns can be `card_footer` in a card view.
        end
      end
    RUBY
  end

  it "does not count card options outside index" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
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
      catalyst do
        index do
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
      catalyst do
        index(view_type: :card) do
          column :avatar, field_type: :image, card_image: true
          column :name, card_title: true
          column :a, card_footer: true
          column :b, card_footer: true
          column :id, lockable: true
        end
      end
    RUBY
  end

  it "counts limited options across multiple index blocks" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :a, card_image: true
        end
        index do
          column :b, card_image: true
                                 ^^^^ Catalyst/ColumnConstraints: Only one column can be `card_image` in a table.
        end
      end
    RUBY
  end

  it "does not count columns inside a nested tab block" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index do
          column :a, card_image: true
          tab :extra, :extra do
            column :b, card_image: true
          end
        end
      end
    RUBY
  end

  it "handles a brace-block index with a numbered param" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        index { column :a, card_image: _1 }
      end
    RUBY
  end
end

RSpec.describe "Catalyst::ColumnConstraints branch awareness" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::ColumnConstraints.new }

  it "does not flag card_image columns on separate if arms" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          if flag
            column :a, field_type: :image, card_image: true
          else
            column :b, field_type: :image, card_image: true
          end
        end
      end
    RUBY
  end

  it "flags a lockable column on an if arm colliding with one after the if" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          if flag
            column :a, lockable: true
          end
          column :b, lockable: true
                               ^^^^ Catalyst/ColumnConstraints: Only one column can be `lockable` in a table.
        end
      end
    RUBY
  end

  it "flags a lockable column before the if colliding with one on an arm" do
    expect_offense(<<~RUBY)
      catalyst do
        actions only: []
        index do
          column :a, lockable: true
          if flag
            column :b, lockable: true
                                 ^^^^ Catalyst/ColumnConstraints: Only one column can be `lockable` in a table.
          end
        end
      end
    RUBY
  end
end

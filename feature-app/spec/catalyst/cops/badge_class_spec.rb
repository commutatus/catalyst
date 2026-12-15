require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::BadgeClass do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a non ct-badge-* class" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :status, field_type: :badge, badge_class: {published: "badge-green"}
                                                                       ^^^^^^^^^^^^^ Catalyst/BadgeClass: Unknown badge class `"badge-green"`. Valid classes: ct-badge-blue, ct-badge-yellow, ct-badge-orange, ct-badge-purple, ct-badge-cyan, ct-badge-green, ct-badge-gray, ct-badge-red.
        end
      end
    RUBY
  end

  it "registers an offense for a non ct-badge-* class on a filter" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          filter :status, :multi_select, badge_class: {published: "badge-green"}
                                                                  ^^^^^^^^^^^^^ Catalyst/BadgeClass: Unknown badge class `"badge-green"`. Valid classes: ct-badge-blue, ct-badge-yellow, ct-badge-orange, ct-badge-purple, ct-badge-cyan, ct-badge-green, ct-badge-gray, ct-badge-red.
        end
      end
    RUBY
  end

  it "does not flag valid badge classes or dynamic hashes" do
    expect_no_offenses(<<~RUBY)
      STATUS_TAG_COLOR = {draft: "ct-badge-yellow", published: "ct-badge-green"}.freeze

      catalyst do
        index do
          column :status, field_type: :badge, badge_class: {draft: "ct-badge-yellow"}
          column :state, field_type: :badge, badge_class: STATUS_TAG_COLOR
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::BadgeClass non-hash crash shapes" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::BadgeClass.new }

  it "flags a lambda badge_class — crashes on .values at boot" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :status, field_type: :badge, badge_class: ->(val) { "ct-badge-\#{val}" }
                                                           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/BadgeClass: `badge_class` must be a hash of status => `ct-badge-*` class.
        end
      end
    RUBY
  end

  it "flags an interpolated string badge_class" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :status, field_type: :badge, badge_class: "ct-badge-\#{variant}"
                                                           ^^^^^^^^^^^^^^^^^^^^^ Catalyst/BadgeClass: `badge_class` must be a hash of status => `ct-badge-*` class.
        end
      end
    RUBY
  end
end

RSpec.describe "Catalyst::BadgeClass blank and symbol literals" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::Catalyst::BadgeClass.new }

  it "does not flag blank badge_class values" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          column :a, badge_class: nil
          column :b, badge_class: []
          column :c, badge_class: false
          column :d, badge_class: ""
        end
      end
    RUBY
  end

  it "accepts ct-badge-* symbol values" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        actions only: []
        index do
          column :a, badge_class: {active: :"ct-badge-green"}
        end
      end
    RUBY
  end
end

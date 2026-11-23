require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::BadgeClass do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for a non cm-badge-* class" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :status, field_type: :badge, badge_class: {published: "badge-green"}
                                                                       ^^^^^^^^^^^^^ CmAdmin/BadgeClass: Unknown badge class `"badge-green"`. Valid classes: cm-badge-blue, cm-badge-yellow, cm-badge-orange, cm-badge-purple, cm-badge-cyan, cm-badge-green, cm-badge-gray, cm-badge-red.
        end
      end
    RUBY
  end

  it "does not flag valid badge classes or dynamic hashes" do
    expect_no_offenses(<<~RUBY)
      STATUS_TAG_COLOR = {draft: "cm-badge-yellow", published: "cm-badge-green"}.freeze

      cm_admin do
        cm_index do
          column :status, field_type: :badge, badge_class: {draft: "cm-badge-yellow"}
          column :state, field_type: :badge, badge_class: STATUS_TAG_COLOR
        end
      end
    RUBY
  end
end

RSpec.describe "CmAdmin::BadgeClass non-hash crash shapes" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { RuboCop::Cop::CmAdmin::BadgeClass.new }

  it "flags a lambda badge_class — crashes on .values at boot" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :status, field_type: :badge, badge_class: ->(val) { "cm-badge-\#{val}" }
                                                           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ CmAdmin/BadgeClass: `badge_class` must be a hash of status => `cm-badge-*` class.
        end
      end
    RUBY
  end

  it "flags an interpolated string badge_class" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_index do
          column :status, field_type: :badge, badge_class: "cm-badge-\#{variant}"
                                                           ^^^^^^^^^^^^^^^^^^^^^ CmAdmin/BadgeClass: `badge_class` must be a hash of status => `cm-badge-*` class.
        end
      end
    RUBY
  end
end

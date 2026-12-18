require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::DeprecatedMethod do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense and autocorrects show_section" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          show_section "Details" do
          ^^^^^^^^^^^^ Catalyst/DeprecatedMethod: `show_section` is deprecated, use `section`.
            field :title
          end
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      catalyst do
        show do
          section "Details" do
            field :title
          end
        end
      end
    RUBY
  end

  it "does not flag section" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        show do
          section "Details" do
            field :title
          end
        end
      end
    RUBY
  end

  it "errors on a removed cm_ DSL name and autocorrects to the new name" do
    expect_offense(<<~RUBY)
      cm_admin do
      ^^^^^^^^ Catalyst/DeprecatedMethod: `cm_admin` was removed in Catalyst, use `catalyst` — the old name raises NoMethodError at boot.
        cm_index do
        ^^^^^^^^ Catalyst/DeprecatedMethod: `cm_index` was removed in Catalyst, use `index` — the old name raises NoMethodError at boot.
          column :title
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      catalyst do
        index do
          column :title
        end
      end
    RUBY
  end

  it "errors on a removed cm_show_section name" do
    expect_offense(<<~RUBY)
      cm_admin do
      ^^^^^^^^ Catalyst/DeprecatedMethod: `cm_admin` was removed in Catalyst, use `catalyst` — the old name raises NoMethodError at boot.
        cm_show do
        ^^^^^^^ Catalyst/DeprecatedMethod: `cm_show` was removed in Catalyst, use `show` — the old name raises NoMethodError at boot.
          cm_show_section "x" do
          ^^^^^^^^^^^^^^^ Catalyst/DeprecatedMethod: `cm_show_section` was removed in Catalyst, use `show_section` — the old name raises NoMethodError at boot.
          end
        end
      end
    RUBY
  end

  it "does not flag cm_ names outside a DSL block" do
    expect_no_offenses(<<~RUBY)
      def helper
        cm_index
      end
    RUBY
  end
end

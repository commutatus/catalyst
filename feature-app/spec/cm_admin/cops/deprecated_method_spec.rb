require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::DeprecatedMethod do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense and autocorrects cm_show_section" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_show do
          cm_show_section "Details" do
          ^^^^^^^^^^^^^^^ CmAdmin/DeprecatedMethod: `cm_show_section` is deprecated, use `cm_section`.
            field :title
          end
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      cm_admin do
        cm_show do
          cm_section "Details" do
            field :title
          end
        end
      end
    RUBY
  end

  it "does not flag cm_section" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_show do
          cm_section "Details" do
            field :title
          end
        end
      end
    RUBY
  end
end

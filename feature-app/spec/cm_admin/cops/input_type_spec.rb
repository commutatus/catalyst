require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

RSpec.describe RuboCop::Cop::CmAdmin::InputType do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for an unknown input_type" do
    expect_offense(<<~RUBY)
      cm_admin do
        cm_new do
          cm_section "Details" do
            form_field :status, input_type: :select
                                            ^^^^^^^ CmAdmin/InputType: Unknown input type `:select`.
          end
        end
      end
    RUBY
  end

  it "does not flag valid or omitted input types" do
    expect_no_offenses(<<~RUBY)
      cm_admin do
        cm_new do
          cm_section "Details" do
            form_field :status, input_type: :single_select
            form_field :name
            form_field :kind, input_type: KIND_INPUT
          end
        end
      end
    RUBY
  end
end

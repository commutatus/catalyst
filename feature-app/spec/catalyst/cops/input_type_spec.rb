require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::InputType do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it "registers an offense for an unknown input_type" do
    expect_offense(<<~RUBY)
      catalyst do
        new do
          section "Details" do
            form_field :status, input_type: :select
                                            ^^^^^^^ Catalyst/InputType: Unknown input type `:select`.
          end
        end
      end
    RUBY
  end

  it "does not flag valid or omitted input types" do
    expect_no_offenses(<<~RUBY)
      catalyst do
        new do
          section "Details" do
            form_field :status, input_type: :single_select
            form_field :name
            form_field :kind, input_type: KIND_INPUT
          end
        end
      end
    RUBY
  end
end

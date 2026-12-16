require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::TitleCase do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new(config) }

  let(:cop_config) { {"Acronyms" => []} }
  let(:config) { RuboCop::Config.new("AllCops" => {"DisplayCopNames" => true}, "Catalyst/TitleCase" => cop_config) }

  it "corrects section titles" do
    expect_offense(<<~RUBY)
      catalyst do
        show do
          section "Location details" do
                  ^^^^^^^^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the section title: `Location Details`.
            nested_form_section 'Life In The Neighborhood' do
                                ^^^^^^^^^^^^^^^^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the section title: `Life in the Neighborhood`.
              field :name
            end
          end
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      catalyst do
        show do
          section "Location Details" do
            nested_form_section 'Life in the Neighborhood' do
              field :name
            end
          end
        end
      end
    RUBY
  end

  it "corrects page titles and display names" do
    expect_offense(<<~RUBY)
      catalyst do
        display_name "Leave types"
                     ^^^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the display name: `Leave Types`.
        index do
          page_title "Leave types"
                     ^^^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the page title: `Leave Types`.
        end
        new page_title: "Add leave type", display_name: "Add" do
                        ^^^^^^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the page title: `Add Leave Type`.
        end
        custom_action name: "remind", display_name: "Send reminder", verb: :post, display_type: :button
                                                    ^^^^^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the display name: `Send Reminder`.
      end
    RUBY

    expect_correction(<<~RUBY)
      catalyst do
        display_name "Leave Types"
        index do
          page_title "Leave Types"
        end
        new page_title: "Add Leave Type", display_name: "Add" do
        end
        custom_action name: "remind", display_name: "Send Reminder", verb: :post, display_type: :button
      end
    RUBY
  end

  it "corrects labels and headers with acronyms" do
    expect_offense(<<~RUBY)
      catalyst do
        index do
          column :api_token, header: "Api token"
                                     ^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the header: `API Token`.
        end
        edit do
          form_field :api_token, input_type: :string, label: "Api token"
                                                             ^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the label: `API Token`.
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      catalyst do
        index do
          column :api_token, header: "API Token"
        end
        edit do
          form_field :api_token, input_type: :string, label: "API Token"
        end
      end
    RUBY
  end

  it "skips symbols, interpolation, I18n keys and code outside the DSL" do
    expect_no_offenses(<<~'RUBY')
      catalyst do
        show page_title: :name do
          section "admin.sections.location" do
            field :name, label: "#{prefix} details"
          end
        end
      end

      section "Location details"
    RUBY
  end

  context "with extra acronyms" do
    let(:cop_config) { {"Acronyms" => %w[DRE]} }

    it "capitalizes them" do
      expect_offense(<<~RUBY)
        catalyst do
          page_title "Dre locations"
                     ^^^^^^^^^^^^^^^ Catalyst/TitleCase: Use Title Case for the page title: `DRE Locations`.
        end
      RUBY

      expect_correction(<<~RUBY)
        catalyst do
          page_title "DRE Locations"
        end
      RUBY
    end
  end
end

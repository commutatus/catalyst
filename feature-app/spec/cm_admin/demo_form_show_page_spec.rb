require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "DemoForm show page", :cm_admin, type: :request do
  let(:currency) { FactoryBot.create(:constant, :currency, name: "USD") }
  let!(:user) { FactoryBot.create(:user, first_name: "Test", last_name: "User") }
  let!(:tag1) { FactoryBot.create(:constant, :tag, name: "Important") }
  let!(:tag2) { FactoryBot.create(:constant, :tag, name: "Urgent") }
  let!(:category1) { FactoryBot.create(:constant, :category, name: "Category A") }
  let!(:category2) { FactoryBot.create(:constant, :category, name: "Category B") }

  let!(:demo_form) do
    FactoryBot.create(:demo_form,
      name: "Display Test Form",
      age: 30,
      price: 199.99,
      user: user,
      currency: currency,
      tag_ids: [tag1.id, tag2.id],
      category_ids: [category1.id, category2.id],
      status: :published,
      description: "This is a test description for the show page",
      is_active: true,
      is_featured: true,
      birth_date: Date.new(1990, 5, 15),
      last_login_at: DateTime.new(2024, 3, 10, 14, 30, 0),
      preference: "option_2",
      form_url: "https://example.com/test-form")
  end

  let(:show) { cm_admin_show(demo_form) }

  def field_node(name) = show.document.at_css("[data-field-name='#{name}']")

  before { cm_admin_sign_in }

  describe "basic fields" do
    it "shows the id, string, integer and decimal fields" do
      expect(show).to have_field(:id).with_value(demo_form.id.to_s)
      expect(show).to have_field(:name).with_value("Display Test Form")
      expect(show).to have_field(:age).with_value("30")
      expect(show).to have_field(:price).with_value("199.99")
    end

    it "labels each field" do
      expect(field_node(:name).at_css(".card-info__label").text).to eq("Name")
      expect(field_node(:form_url).at_css(".card-info__label").text.squish).to eq("Form URL")
    end

    it "shows the text and preference fields" do
      expect(show).to have_field(:description).with_value("This is a test description for the show page")
      expect(show).to have_field(:preference).with_value("option_2")
    end

    it "shows a boolean as Yes" do
      expect(show).to have_field(:is_active).with_value("Yes")
    end
  end

  describe "status badge" do
    {published: "cm-badge-green", draft: "cm-badge-yellow", rejected: "cm-badge-red", archived: "cm-badge-gray"}.each do |status, badge|
      it "shows #{status} with the #{badge} badge" do
        demo_form.update_column(:status, DemoForm.statuses.fetch(status.to_s))

        expect(show).to have_field(:status).with_value(status.to_s.upcase)
        expect(field_node(:status).at_css(".#{badge}")).to be_present
      end
    end
  end

  describe "associations and arrays" do
    it "shows values read through a belongs_to association" do
      expect(show).to have_field(:currency_name).with_value("USD")
      expect(show).to have_field(:full_name).with_value(user.full_name)
    end

    it "shows array values as comma-separated names" do
      expect(show).to have_field(:tag_names).with_value("Important, Urgent")
      expect(show).to have_field(:category_names).with_value("Category A, Category B")
    end
  end

  describe "dates" do
    it "shows a date in the declared format" do
      expect(show).to have_field(:birth_date).with_value("15-05-1990")
    end
  end

  describe "rich text" do
    before do
      demo_form.content.body = "<p>This is <strong>rich text</strong> content</p>"
      demo_form.save!
    end

    it "renders the formatted content" do
      expect(show).to have_field(:content).with_value(/This is rich text content/)
      expect(field_node(:content).to_html).to include("<strong>rich text</strong>")
    end
  end

  describe "link field" do
    it "shows the URL as a link with the declared text" do
      link = field_node(:form_url).at_css("a")

      expect(link.text.squish).to eq("View Form")
      expect(link["href"]).to eq("https://example.com/test-form")
    end

    it "shows no link for an empty URL" do
      demo_form.update!(form_url: nil)

      expect(show).to have_field(:form_url)
      expect(field_node(:form_url).at_css("a")).to be_nil
    end
  end

  describe "attachments" do
    it "shows the image and documents fields" do
      expect(show).to have_field(:image).and have_field(:documents)
    end

    it "shows the image when one is attached" do
      demo_form.image.attach(io: Rails.root.join("spec/support/fixtures/Image3.png").open, filename: "Image3.png", content_type: "image/png")

      expect(field_node(:image).at_css("img")).to be_present
    end
  end

  describe "conditional display (display_if)" do
    context "when is_active is true" do
      it "shows the price field, the Active Section and the Constant Maps tab" do
        expect(show).to have_field(:price).and have_field(:is_active).and have_tab(:constant_maps)
        expect(show.document.css(".section-heading").map(&:text)).to include("Active Section")
      end
    end

    context "when is_active is false" do
      before { demo_form.update!(is_active: false, price: 99.99) }

      it "hides the price field, the Active Section and the Constant Maps tab" do
        expect(show).not_to have_field(:price)
        expect(show).not_to have_field(:is_active)
        expect(show).not_to have_tab(:constant_maps)
        expect(show.document.css(".section-heading").map(&:text)).not_to include("Active Section")
      end
    end
  end

  describe "tabs" do
    it "opens the profile tab by default" do
      expect(show).to have_tab(:show)
      expect(show.document.at_css("ul.tabs .nav-link.active").text.squish).to eq("Profile")
      expect(show.document.css(".section-heading").map(&:text)).to include("Demo Form details")
    end
  end
end

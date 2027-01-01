require "rails_helper"
require "catalyst/testing/factory_draft"

RSpec.describe Catalyst::Testing::FactoryDraft do
  def draft(klass, **) = described_class.new(klass, **)

  def model(parent = BlogPost, &block)
    Class.new(parent) do
      def self.name = "DraftProbe"
      class_eval(&block)
    end
  end

  it "drafts a FactoryBot factory with the required associations and attributes only" do
    expect(draft(BlogPost).path).to eq("spec/factories/blog_posts.rb")
    expect(draft(BlogPost).source).to eq(<<~'RUBY')
      FactoryBot.define do
        factory :blog_post do
          user
          blog_category
          sequence(:title) { |n| "Blog post title #{n}" }
        end
      end
    RUBY
  end

  it "drafts a Fabrication fabricator" do
    expect(draft(BlogPost, style: :fabrication).path).to eq("spec/fabricators/blog_post_fabricator.rb")
    expect(draft(BlogPost, style: :fabrication).source).to eq(<<~'RUBY')
      Fabricator(:blog_post) do
        user { Fabricate(:user) }
        blog_category { Fabricate(:blog_category) }
        title { sequence(:title, 1) { |n| "Blog post title #{n}" } }
      end
    RUBY
  end

  it "names the class of a namespaced model, and the factory of an association named differently" do
    source = draft(Billing::LineItem).source

    expect(source).to include('factory :billing_line_item, class: "Billing::LineItem" do')
    expect(source).to include("association :invoice, factory: :billing_invoice")
  end

  it "confirms a password" do
    expect(draft(User).source).to include("password {").and include("password_confirmation {")
  end

  it "leaves out state machine columns and validations that do not apply to a new record" do
    source = draft(ExpenseClaim).source

    expect(source).to include("title {", "amount { 1 }")
    expect(source).not_to match(/status|rejection_comment/)
  end

  it "respects length, number and inclusion rules" do
    source = draft(model(DemoForm) do
      validates :name, uniqueness: true, length: {maximum: 12}
      validates :age, numericality: {greater_than: 4}
      validates :email, presence: true, inclusion: {in: %w[a@example.com b@example.com]}
    end).source

    expect(source).to include("age { 5 }", 'email { "a@example.com" }')
    expect(source[/sequence\(:name\) \{ \|n\| "(.*)" \}/, 1].delete_suffix("\#{n}").length).to be <= 8
  end

  it "rejects an unknown style" do
    expect { draft(BlogPost, style: :fixtures) }.to raise_error(ArgumentError, /factory_bot, fabrication/)
  end
end

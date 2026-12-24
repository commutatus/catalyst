require "rails_helper"
require "catalyst/testing"

RSpec.describe Catalyst::Testing::DslVerifier do
  let(:ar_model) do
    Class.new(BlogPost) do
      scope :published_between, ->(from, to) { where(published_at: from..to) }
      scope :bad_sql, ->(value) { where("no_such_column = ?", value) }

      def self.name = "VerifierProbe"

      def summary = title.to_s.first(20)
    end
  end

  def issues_for(**, &block)
    Catalyst::Testing.verify(Catalyst::Model.new(ar_model, &block), **).map(&:to_s)
  end

  it "reports nothing for a definition that only names things that exist" do
    issues = issues_for do
      actions only: %i[index show]
      index do
        filter :is_featured, :single_select, filter_with: :featured_filter, helper_method: :ct_boolean_filter_options
        column :title
        column :summary
        column :full_name, field_type: :association, association_name: :user, association_type: :belongs_to
      end
      show do
        section "Details" do
          field :published_at
        end
      end
    end

    expect(issues).to be_empty
  end

  it "reports columns that share a field name" do
    issues = issues_for do
      actions only: %i[index]
      index do
        column :created_at, header: "Author Since", field_type: :association, association_name: :user, association_type: :belongs_to
        column :created_at, header: "Category Since", field_type: :association, association_name: :blog_category, association_type: :belongs_to
      end
    end

    expect(issues).to contain_exactly(a_string_including("Author Since, Category Since share this field name"))
  end

  it "accepts columns that share a field name when they are ignored" do
    issues = issues_for(ignore: [/index column :title: .* share this field name/]) do
      actions only: %i[index]
      index do
        column :title, header: "Admin Title", display_if: ->(user) { user.super_admin? }
        column :title, header: "Title", display_if: ->(user) { !user.super_admin? }
      end
    end

    expect(issues).to be_empty
  end

  it "reports a column whose attribute was removed or renamed" do
    issues = issues_for do
      actions only: %i[index]
      index { column :subtitle }
    end

    expect(issues).to contain_exactly(a_string_including("has no attribute or method #subtitle"))
  end

  it "reports an association column whose target method is missing" do
    issues = issues_for do
      actions only: %i[index]
      index { column :nickname, field_type: :association, association_name: :user, association_type: :belongs_to }
    end

    expect(issues).to contain_exactly(a_string_including("User (via :user) has no attribute or method #nickname"))
  end

  it "reports a helper_method that no helper defines" do
    issues = issues_for do
      actions only: %i[index]
      index { column :title, field_type: :custom, helper_method: :no_such_helper }
    end

    expect(issues).to contain_exactly(a_string_including("helper_method :no_such_helper is not defined"))
  end

  it "reports a filter scope with the wrong signature" do
    issues = issues_for do
      actions only: %i[index]
      index { filter :published_at, :date, filter_with: :published_between }
    end

    expect(issues).to contain_exactly(a_string_including("filter_with :published_between raised ArgumentError"))
  end

  it "reports a filter scope whose SQL is invalid" do
    issues = issues_for do
      actions only: %i[index]
      index { filter :title, :string, filter_with: :bad_sql }
    end

    expect(issues).to contain_exactly(a_string_including("filter_with :bad_sql raised ActiveRecord::StatementInvalid"))
  end

  it "does not call scopes when probing is off" do
    issues = issues_for(probe: false) do
      actions only: %i[index]
      index { filter :published_at, :date, filter_with: :published_between }
    end

    expect(issues).to be_empty
  end

  it "reports a filter on something that is not a column" do
    issues = issues_for do
      actions only: %i[index]
      index { filter :summary, :string }
    end

    expect(issues).to contain_exactly(a_string_including("blog_posts.summary is not a column"))
  end

  it "reports a missing partial, a missing form attribute and a display_if with the wrong arity" do
    issues = issues_for do
      actions only: %i[index show new]
      show do
        section "Map", partial: "/blog_posts/no_such_partial"
      end
      new do
        section "Details" do
          form_field :headline, input_type: :string
          form_field :title, input_type: :string, display_if: -> { true }
        end
      end
    end

    expect(issues).to contain_exactly(
      a_string_including('template "/blog_posts/no_such_partial" was not found'),
      a_string_including("has no attribute or accessor #headline"),
      a_string_including("display_if lambda takes 0 argument(s)")
    )
  end

  it "drops issues matching the ignore list" do
    issues = issues_for(ignore: [/#subtitle/]) do
      actions only: %i[index]
      index { column :subtitle }
    end

    expect(issues).to be_empty
  end
end

require "rails_helper"
require "cm_admin/testing"

RSpec.describe CmAdmin::Testing::ConfigVerifier do
  let(:ar_model) do
    Class.new(ApplicationRecord) do
      self.table_name = "blog_posts"

      belongs_to :user
      scope :published_between, ->(from, to) { where(published_at: from..to) }
      scope :titled, ->(value) { where(title: value) }
      scope :bad_sql, ->(value) { where("no_such_column = ?", value) }

      def self.name = "VerifierProbe"

      def summary = title.to_s.first(20)
    end
  end

  def issues_for(**, &block)
    CmAdmin::Testing.verify(CmAdmin::Model.new(ar_model, &block), **).map(&:to_s)
  end

  it "reports nothing for a configuration that only names things that exist" do
    issues = issues_for do
      actions only: %i[index show]
      cm_index do
        filter :title, :string, filter_with: :titled
        column :title
        column :summary
        column :full_name, field_type: :association, association_name: :user, association_type: :belongs_to
      end
      cm_show do
        cm_section "Details" do
          field :published_at
        end
      end
    end

    expect(issues).to be_empty
  end

  it "reports a column whose attribute was removed or renamed" do
    issues = issues_for do
      actions only: %i[index]
      cm_index { column :subtitle }
    end

    expect(issues).to contain_exactly(a_string_including("has no attribute or method #subtitle"))
  end

  it "reports an association column whose target method is missing" do
    issues = issues_for do
      actions only: %i[index]
      cm_index { column :nickname, field_type: :association, association_name: :user, association_type: :belongs_to }
    end

    expect(issues).to contain_exactly(a_string_including("User (via :user) has no attribute or method #nickname"))
  end

  it "reports a helper_method that no helper defines" do
    issues = issues_for do
      actions only: %i[index]
      cm_index { column :title, field_type: :custom, helper_method: :no_such_helper }
    end

    expect(issues).to contain_exactly(a_string_including("helper_method :no_such_helper is not defined"))
  end

  it "reports a filter scope with the wrong signature" do
    issues = issues_for do
      actions only: %i[index]
      cm_index { filter :published_at, :date, filter_with: :published_between }
    end

    expect(issues).to contain_exactly(a_string_including("filter_with :published_between raised ArgumentError"))
  end

  it "reports a filter scope whose SQL is invalid" do
    issues = issues_for do
      actions only: %i[index]
      cm_index { filter :title, :string, filter_with: :bad_sql }
    end

    expect(issues).to contain_exactly(a_string_including("filter_with :bad_sql raised ActiveRecord::StatementInvalid"))
  end

  it "does not call scopes when probing is off" do
    issues = issues_for(probe: false) do
      actions only: %i[index]
      cm_index { filter :published_at, :date, filter_with: :published_between }
    end

    expect(issues).to be_empty
  end

  it "reports a filter on something that is not a column" do
    issues = issues_for do
      actions only: %i[index]
      cm_index { filter :summary, :string }
    end

    expect(issues).to contain_exactly(a_string_including("blog_posts.summary is not a column"))
  end

  it "reports a missing partial, a missing form attribute and a display_if with the wrong arity" do
    issues = issues_for do
      actions only: %i[index show new]
      cm_show do
        cm_section "Map", partial: "/blog_posts/no_such_partial"
      end
      cm_new do
        cm_section "Details" do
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
      cm_index { column :subtitle }
    end

    expect(issues).to be_empty
  end
end

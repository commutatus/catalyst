# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Filter badge_class" do
  def index_filter(ct_model_name, column_name)
    ct_model = Catalyst::Model.find_by(name: ct_model_name)
    ct_model.available_actions.find { |action| action.name.to_s == "index" }.filters
      .find { |filter| filter.db_column_name.to_s == column_name.to_s }
  end

  def define_model(name, &block)
    model = Class.new(ApplicationRecord) do
      self.table_name = "demo_forms"
      enum :status, {draft: 0, published: 1}
    end
    model.catalyst(&block)
    stub_const(name, model)
    Catalyst.initialize_pending_model(model)
  end

  describe Catalyst::Models::Filter do
    it "looks up the badge class by option value" do
      filter = described_class.new(db_column_name: :status, filter_type: :single_select,
        options: {badge_class: {draft: :"ct-badge-blue"}})

      expect(filter.badge_class_for("draft")).to eq("ct-badge-blue")
      expect(filter.badge_class_for(:draft)).to eq("ct-badge-blue")
      expect(filter.badge_class_for("published")).to be_nil
    end

    it "looks up integer keys using numeric or string option values" do
      filter = described_class.new(db_column_name: :priority_id, filter_type: :single_select,
        options: {badge_class: {1 => "ct-badge-blue"}})

      expect(filter.badge_class_for(1)).to eq("ct-badge-blue")
      expect(filter.badge_class_for("1")).to eq("ct-badge-blue")
    end

    it "rejects unknown badge classes" do
      expect {
        described_class.new(db_column_name: :status, filter_type: :single_select, options: {badge_class: {draft: "badge-blue"}})
      }.to raise_error(ArgumentError, /badge_class must contain only valid badge classes.*filter status/)
    end
  end

  describe "inheriting the column's badge_class" do
    after { Catalyst::Model.delete_entity("BadgeFilterForm") }

    it "uses the colours of a badge column declared after the filter" do
      define_model("BadgeFilterForm") do
        actions only: %i[index]
        index do
          filter :status, :multi_select
          column :status, field_type: :badge, badge_class: {draft: "ct-badge-yellow", published: "ct-badge-green"}
        end
      end

      expect(index_filter("BadgeFilterForm", :status).badge_class_for("published")).to eq("ct-badge-green")
    end

    it "uses the colours of a badge column declared before the filter" do
      define_model("BadgeFilterForm") do
        actions only: %i[index]
        index do
          column :status, field_type: :badge, badge_class: {draft: "ct-badge-yellow"}, add_to_filter: false
          filter :status, :single_select
        end
      end

      expect(index_filter("BadgeFilterForm", :status).badge_class_for("draft")).to eq("ct-badge-yellow")
    end

    it "colours the filter generated from the column" do
      define_model("BadgeFilterForm") do
        actions only: %i[index]
        index do
          column :status, field_type: :badge, badge_class: {draft: "ct-badge-yellow"}
        end
      end

      expect(index_filter("BadgeFilterForm", :status).badge_class_for("draft")).to eq("ct-badge-yellow")
    end

    it "keeps the filter's own badge_class" do
      define_model("BadgeFilterForm") do
        actions only: %i[index]
        index do
          filter :status, :multi_select, badge_class: {draft: "ct-badge-red"}
          column :status, field_type: :badge, badge_class: {draft: "ct-badge-yellow"}
        end
      end

      expect(index_filter("BadgeFilterForm", :status).badge_class_for("draft")).to eq("ct-badge-red")
    end
  end

  it "colours the blog post status filter options in the filter bar" do
    view = Object.new.extend(Catalyst::ViewHelpers)
    view.instance_variable_set(:@model, Catalyst::Model.find_by(name: "BlogPost"))
    view.define_singleton_method(:params) { {} }
    view.define_singleton_method(:select_options_for_blog_post_status) { [%w[Draft draft], %w[Published published]] }

    expect(view.select_filter_option_pairs(index_filter("BlogPost", :status))).to include(
      ["DRAFT", "draft", {badge_class: "ct-badge-blue"}], ["PUBLISHED", "published", {badge_class: "ct-badge-green"}]
    )
  end
end

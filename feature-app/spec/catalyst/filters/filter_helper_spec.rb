# frozen_string_literal: true

require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::FilterHelper do
  let(:view) do
    Object.new.extend(Catalyst::ViewHelpers).tap do |v|
      v.instance_variable_set(:@model, nil)
      v.instance_variable_set(:@associated_model, nil)
    end
  end

  def build_filter(options_list = nil, allow_empty_option: nil, filter_type: :single_select, fetch_config: nil)
    options = {}
    if options_list
      view.define_singleton_method(:school_options) { options_list }
      options[:helper_method] = :school_options
    end
    options[:allow_empty_option] = allow_empty_option unless allow_empty_option.nil?
    options[:fetch_config] = fetch_config if fetch_config
    Catalyst::Models::Filter.new(
      db_column_name: :school_id,
      filter_type: filter_type,
      options: options
    )
  end

  describe "#filter_empty_option_allowed?" do
    it "returns false when allow_empty_option is explicitly false" do
      filter = build_filter([["Version A", 1]], allow_empty_option: false)

      expect(view.send(:filter_empty_option_allowed?, filter)).to be false
    end

    it "returns true when allow_empty_option is not set" do
      filter = build_filter([["Version A", 1]])

      expect(view.send(:filter_empty_option_allowed?, filter)).to be true
    end
  end

  describe "#filter_options_for" do
    it "does not prepend the (Empty) option when allow_empty_option is false" do
      filter = build_filter([["Version A", 1], ["Version B", 2]], allow_empty_option: false)

      expect(view.filter_options_for(filter)).to eq([["Version A", 1], ["Version B", 2]])
    end

    it "prepends the (Empty) option by default" do
      filter = build_filter([["Version A", 1]])

      expect(view.filter_options_for(filter)).to eq([["(Empty)", "ct_empty"], ["Version A", 1]])
    end

    it "uses the built-in boolean helper for Yes/No options" do
      filter = Catalyst::Models::Filter.new(
        db_column_name: :is_featured,
        filter_type: :single_select,
        options: {helper_method: :ct_boolean_filter_options, allow_empty_option: false}
      )

      expect(view.filter_options_for(filter)).to eq([["Yes", true], ["No", false]])
    end

    it "preserves titleized enum option labels and their values" do
      model = double(ar_model: double(defined_enums: {"status" => {"in_progress" => 0}}, statuses: {"in_progress" => 0}))
      allow(model).to receive(:state_machine_states).with(:status).and_return(nil)
      view.instance_variable_set(:@model, model)
      filter = Catalyst::Models::Filter.new(db_column_name: :status, filter_type: :single_select,
        options: {allow_empty_option: false})

      expect(view.filter_options_for(filter)).to eq([["In Progress", "in_progress"]])
    end

    it "preserves helper labels and badge attributes for rendering" do
      model = double(ar_model: double(defined_enums: {"status" => {"draft" => 0}}))
      allow(model).to receive(:state_machine_states).with(:status).and_return(nil)
      view.instance_variable_set(:@model, model)
      options = [["Draft", "draft", {badge_class: "ct-badge-blue"}]].freeze
      view.define_singleton_method(:status_options) { options }
      filter = Catalyst::Models::Filter.new(db_column_name: :status, filter_type: :single_select,
        options: {helper_method: :status_options, allow_empty_option: false})

      expect(view.filter_options_for(filter)).to eq([["Draft", "draft", {badge_class: "ct-badge-blue"}]])
      expect(options.first.first).to eq("Draft")
    end

    context "with a fetch_config filter" do
      let(:searchable_class) do
        Class.new(User) do
          scope :catalyst_search, ->(search:) { where("first_name ILIKE ?", "%#{search}%") }
        end
      end

      before { stub_const("FetchUser", searchable_class) }

      it "returns only the selected options" do
        user = FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Fetch")
        filter = build_filter(fetch_config: {model: "FetchUser", scope_name: "catalyst_search"})

        expect(view.filter_options_for(filter, value: user.id)).to eq(
          [["(Empty)", "ct_empty"], [user.ct_display_name, user.id]]
        )
      end

      it "falls back to the helper options when the fetch value_method is not a column" do
        filter = build_filter([["Version A", 1]],
          fetch_config: {model: "FetchUser", scope_name: "catalyst_search", value_method: "full_name"})

        expect(view.filter_options_for(filter, value: "x")).to eq([["(Empty)", "ct_empty"], ["Version A", 1]])
      end

      it "resolves a lambda fetch config with Current.user" do
        Current.user = FactoryBot.create(:admin_user)
        received = nil
        filter = build_filter(fetch_config: lambda { |user|
          received = user
          {model: "FetchUser", scope_name: "catalyst_search"}
        })

        view.filter_options_for(filter, value: 1)

        expect(received).to eq(Current.user)
      ensure
        Current.user = nil
      end
    end
  end

  describe "#filter_input_data" do
    it "commits single select filters on change" do
      data = view.filter_input_data(build_filter)

      expect(data["bs-min-width"]).to eq("240")
      expect(data["bs-max-width"]).to eq("400")
      expect(data[:action]).to include("click->filter#openFilter", "change->filter#commitSelectFilter")
      expect(data).not_to have_key("bs-toggle")
    end

    it "does not commit multi select filters on change" do
      data = view.filter_input_data(build_filter(filter_type: :multi_select))

      expect(data["bs-min-width"]).to eq("240")
      expect(data[:action]).not_to include("commitSelectFilter")
    end

    it "exposes the fetch url and dependent fields for fetch_config filters" do
      view.define_singleton_method(:catalyst) { Catalyst::Engine.routes.url_helpers }
      filter = build_filter(fetch_config: {model: "User", scope_name: "catalyst_search",
                                           dependent_fields: [:school_id]})

      data = view.filter_input_data(filter)

      expect(data[:controller]).to eq("select")
      expect(data["select-fetch-url-value"]).to include("/fetch_options?config=")
      expect(data["select-dependent-fields-value"]).to eq("school_id" => "school_id")
    end
  end

  describe "#select_filter_chip_display_value" do
    before { view.define_singleton_method(:params) { {} } }

    it "shows the selected option label" do
      filter = build_filter([["Version A", "1"], ["Version B", "2"]])

      expect(view.select_filter_chip_display_value(filter, "1")).to eq("Version A")
    end

    it "falls back to the raw value when the selection cannot be resolved" do
      filter = build_filter(fetch_config: {model: "User", scope_name: "catalyst_search"})

      expect(view.select_filter_chip_display_value(filter, "999")).to eq("999")
    end

    it "summarizes multiple selected options" do
      filter = build_filter([["Version A", "1"], ["Version B", "2"], ["Version C", "3"]],
        filter_type: :multi_select)

      expect(view.select_filter_chip_display_value(filter, %w[1 2])).to eq("Version A + 1")
    end

    it "returns nil for blank values" do
      filter = build_filter([["Version A", "1"]])

      expect(view.select_filter_chip_display_value(filter, nil)).to be_nil
      expect(view.select_filter_chip_display_value(filter, "")).to be_nil
    end
  end

  describe "#filter_option_pair" do
    let(:filter) do
      Catalyst::Models::Filter.new(db_column_name: :status, filter_type: :multi_select,
        options: {badge_class: {draft: "ct-badge-blue"}})
    end

    it "returns a plain pair for options without a badge colour" do
      expect(view.filter_option_pair(["Published", :published], filter)).to eq(["Published", "published"])
      expect(view.filter_option_pair("Archived")).to eq(["Archived", "Archived"])
    end

    it "uses uppercase badge labels for selected chips after a refresh" do
      view.define_singleton_method(:params) { {} }
      view.define_singleton_method(:status_options) { [["Draft", "draft"], ["Published", "published"]] }
      filter.helper_method = :status_options

      expect(view.select_filter_selected_pairs(filter, ["draft"])).to eq([["DRAFT", "draft", {badge_class: "ct-badge-blue"}]])
      expect(view.select_filter_chip_display_value(filter, ["draft"])).to eq("DRAFT")
      expect(view.select_filter_chip_display_value(filter, ["published"])).to eq("Published")
    end

    it "adds the filter's badge_class for the option value" do
      expect(view.filter_option_pair(["Draft", :draft], filter)).to eq(["DRAFT", "draft", {badge_class: "ct-badge-blue"}])
    end

    it "prefers the badge_class given with the option" do
      option = ["Draft", "draft", {badge_class: "ct-badge-red", data: {group: "x"}}]

      expect(view.filter_option_pair(option, filter)).to eq(["DRAFT", "draft", {badge_class: "ct-badge-red", data: {group: "x"}}])
    end

    it "ignores a non-hash third element" do
      expect(view.filter_option_pair(["Published", "published", "extra"])).to eq(["Published", "published"])
    end
  end

  describe "#filter_fetch_data" do
    it "returns empty data without a fetch_config" do
      expect(view.filter_fetch_data(build_filter)).to eq({})
    end

    it "builds a signed fetch url and dependent fields map" do
      view.define_singleton_method(:catalyst) { Catalyst::Engine.routes.url_helpers }
      filter = build_filter(fetch_config: {model: "User", scope_name: "catalyst_search",
                                           dependent_fields: [:school_id]})

      data = view.filter_fetch_data(filter)
      token = URI.decode_www_form(URI.parse(data[:fetch_url]).query).to_h["config"]

      expect(Catalyst::Models::FetchConfig.from_signed(token).model).to eq("User")
      expect(data[:dependent_fields]).to eq("school_id" => "school_id")
    end
  end
end

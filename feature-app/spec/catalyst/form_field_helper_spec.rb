# frozen_string_literal: true

require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::FormFieldHelper do
  let(:view) { Object.new.extend(Catalyst::ViewHelpers) }
  let(:searchable_class) do
    Class.new(User) do
      scope :catalyst_search, ->(search:) { where("first_name ILIKE ?", "%#{search}%") }
    end
  end

  before { stub_const("FetchUser", searchable_class) }

  def build_field(**attributes)
    Catalyst::Models::FormField.new(:user_id, :single_select, attributes)
  end

  describe "unique selects" do
    %i[single_select multi_select].each do |input_type|
      it "passes uniqueness to the #{input_type} component" do
        field = Catalyst::Models::FormField.new(:user_id, input_type, unique: true, collection: [])
        form = ActionView::Helpers::FormBuilder.new(:demo_form, DemoForm.new, view, {})
        view.define_singleton_method(:render) { |component| component }
        allow(view).to receive(:build_field_attributes).and_wrap_original do |method, *args, **kwargs|
          expect(args[4]).to include(select_unique_value: true)
          method.call(*args, **kwargs)
        end

        view.send(:"ct_#{input_type}_field", form, field, nil, "")
      end
    end

    it "does not enable uniqueness by default" do
      expect(build_field.unique).to be_falsey
    end
  end

  describe "#fetch_selected_options" do
    it "resolves selected values through the fetch config" do
      user = FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Fetch")
      field = build_field(fetch_config: {model: "FetchUser", scope_name: "catalyst_search"})

      expect(view.send(:fetch_selected_options, nil, field, [user.id], field.fetch_config(nil))).to eq(
        [[user.ct_display_name, user.id]]
      )
    end

    it "falls back to the collection when the fetch value_method is not a column" do
      field = build_field(collection: [["Version A", 1]],
        fetch_config: {model: "FetchUser", scope_name: "catalyst_search", value_method: "full_name"})

      expect(view.send(:fetch_selected_options, nil, field, ["x"], field.fetch_config(nil))).to eq([["Version A", 1]])
    end

    it "falls back to the helper method when no collection is configured" do
      field = build_field(helper_method: :user_options,
        fetch_config: {model: "FetchUser", scope_name: "catalyst_search", value_method: "full_name"})
      object = DemoForm.new

      view.define_singleton_method(:user_options) { |record, field_name| [["Helper", "#{record.class}-#{field_name}"]] }

      expect(view.send(:fetch_selected_options, object, field, ["x"], field.fetch_config(object))).to eq([["Helper", "DemoForm-user_id"]])
    end
  end

  describe "#select_fetch_data_attributes" do
    let(:form_obj) { ActionView::Helpers::FormBuilder.new(:demo_form, DemoForm.new, view, {}) }

    before { view.define_singleton_method(:catalyst) { Catalyst::Engine.routes.url_helpers } }

    it "returns empty attributes without a fetch config" do
      expect(view.send(:select_fetch_data_attributes, form_obj, build_field)).to eq({})
    end

    it "builds a signed fetch url bound to the form object" do
      field = build_field(fetch_config: {model: "FetchUser", scope_name: "catalyst_search",
                                         dependent_fields: [:currency_id]})

      data = view.send(:select_fetch_data_attributes, form_obj, field)
      token = URI.decode_www_form(URI.parse(data[:select_fetch_url_value]).query).to_h["config"]
      config = Catalyst::Models::FetchConfig.from_signed(token)

      expect(config.model).to eq("FetchUser")
      expect(config.to_h[:object_class]).to eq("DemoForm")
      expect(data[:select_dependent_fields_value]).to eq("currency_id" => "demo_form[currency_id]")
    end

    it "resolves a lambda fetch config with the form record" do
      received = nil
      field = build_field(fetch_config: lambda { |record|
        received = record
        {model: "FetchUser", scope_name: "catalyst_search"}
      })

      view.send(:select_fetch_data_attributes, form_obj, field)

      expect(received).to eq(form_obj.object)
    end
  end
end

# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CmAdmin::ViewHelpers::FilterHelper do
  let(:view) do
    Object.new.extend(CmAdmin::ViewHelpers).tap do |v|
      v.instance_variable_set(:@model, nil)
      v.instance_variable_set(:@associated_model, nil)
    end
  end

  def build_filter(collection:, allow_empty_option: nil)
    options = { collection: collection }
    options[:allow_empty_option] = allow_empty_option unless allow_empty_option.nil?
    CmAdmin::Models::Filter.new(
      db_column_name: :school_id,
      filter_type: :single_select,
      options: options
    )
  end

  describe '#empty_option_allowed?' do
    it 'returns false when allow_empty_option is explicitly false' do
      filter = build_filter(collection: [['Version A', 1]], allow_empty_option: false)

      expect(view.send(:empty_option_allowed?, filter)).to be false
    end

    it 'returns true when allow_empty_option is not set' do
      filter = build_filter(collection: [['Version A', 1]])

      expect(view.send(:empty_option_allowed?, filter)).to be true
    end
  end

  describe '#get_select_filter_options' do
    it 'does not prepend the (Empty) option when allow_empty_option is false' do
      filter = build_filter(collection: [['Version A', 1], ['Version B', 2]], allow_empty_option: false)

      expect(view.send(:get_select_filter_options, filter)).to eq([['Version A', 1], ['Version B', 2]])
    end

    it 'prepends the (Empty) option by default' do
      filter = build_filter(collection: [['Version A', 1]])

      expect(view.send(:get_select_filter_options, filter)).to eq([['(Empty)', 'cm_empty'], ['Version A', 1]])
    end
  end

  describe '#selected_value_text' do
    it 'shows the option label for a single-option collection' do
      expect(view.send(:selected_value_text, [['Version A', 1]], '1')).to eq('Version A')
    end

    it 'shows the option label for multi-option collections' do
      options = [['Version A', 1], ['Version B', 2]]

      expect(view.send(:selected_value_text, options, '2')).to eq('Version B')
    end

    it 'falls back to the raw value for flat string collections' do
      expect(view.send(:selected_value_text, %w[Version-A Version-B], 'Version-A')).to eq('Version-A')
    end

    it 'returns the raw value when nothing is selected' do
      expect(view.send(:selected_value_text, [['Version A', 1]], nil)).to be_nil
    end

    it 'returns the raw value for an empty collection' do
      expect(view.send(:selected_value_text, [], '1')).to eq('1')
    end
  end
end

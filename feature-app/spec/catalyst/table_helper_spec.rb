require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::TableHelper do
  let(:helper) do
    Class.new do
      include Catalyst::ViewHelpers::TableHelper

      def is_show_action_available(_ct_model, _record) = true

      def ct_path(_action, record, _record2) = "/catalyst/blog_posts/#{record.id}"
    end.new
  end

  let(:record) { Struct.new(:id).new(7) }

  # RecordsTable passes column.source (the raw model column, symbol field_type)
  # to the link lambdas, so exercise that path rather than a TableColumn.
  def column_for(field_type)
    Catalyst::Models::Column.new("attachment", field_type:)
  end

  describe "#index_record_link" do
    it "links a plain first column to the record's show page" do
      link = helper.index_record_link(nil)

      expect(link.call(record, column_for(:string))).to eq("/catalyst/blog_posts/7")
    end

    it "leaves first-column cells that render their own content unlinked" do
      link = helper.index_record_link(nil)

      %i[link custom attachment drawer image].each do |field_type|
        expect(link.call(record, column_for(field_type))).to be_nil, "expected #{field_type} to stay unlinked"
      end
    end

    it "returns nothing when the show action is not available" do
      allow(helper).to receive(:is_show_action_available).and_return(false)
      link = helper.index_record_link(nil)

      expect(link.call(record, column_for(:string))).to be_nil
    end
  end
end

require "rails_helper"

RSpec.describe "DemoForm index listing", type: :request do
  let(:user) { cm_admin_sign_in }
  let!(:demo_forms) { FactoryBot.create_list(:demo_form, 5, user:) }
  let!(:published_form) { FactoryBot.create(:demo_form, name: "Published Form", status: :published, user:) }
  let!(:draft_form) { FactoryBot.create(:demo_form, name: "Draft Form", status: :draft, user:) }

  it "lists the records" do
    expect(cm_admin_index(DemoForm)).to include_records(*demo_forms, published_form, draft_form)
  end

  it "shows the declared columns" do
    index = cm_admin_index(DemoForm)

    expect(index).to have_column(:id).and have_column(:name).and have_column(:status).and have_column(:user_id)
  end

  it "shows each record's values" do
    index = cm_admin_index(DemoForm)

    expect(index).to have_column(:id).with_value(demo_forms.first, demo_forms.first.id.to_s)
    expect(index).to have_column(:name).with_value(demo_forms.first, demo_forms.first.name)
    expect(index).to have_column(:status).with_value(published_form, "PUBLISHED")
    expect(index).to have_column(:status).with_value(draft_form, "DRAFT")
  end

  it "filters by status" do
    index = cm_admin_index(DemoForm, filters: {status: "draft"})

    expect(index).to include_records(draft_form)
    expect(index).not_to list_records(published_form)
  end

  describe "pagination" do
    before do
      DemoForm.where.not(id: [*demo_forms, published_form, draft_form]).destroy_all
      FactoryBot.create_list(:demo_form, 20, user:)
    end

    it "counts every record and lists one page of them" do
      index = cm_admin_index(DemoForm, per_page: 10)

      expect(index).to list_count(27)
      expect(index.record_ids.size).to eq(10)
    end

    it "lists the next records on the second page" do
      oldest_first = DemoForm.order(:created_at, :id).to_a

      index = cm_admin_index(DemoForm, sort: {created_at: :asc}, per_page: 10, page: 3)

      expect(index).to list_records(oldest_first.last(7)).in_order
    end
  end

  describe "edge cases" do
    it "handles an empty result set" do
      DemoForm.destroy_all

      expect(cm_admin_index(DemoForm)).to list_count(0).and list_records
    end

    it "handles invalid filter parameters gracefully" do
      get cm_admin_path(DemoForm, :index), params: {filters: {invalid: "test"}}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Demo Form")
    end
  end
end

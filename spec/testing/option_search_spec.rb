require "rails_helper"

RSpec.describe Catalyst::Testing::OptionSearch do
  let(:option_class) do
    Class.new(User) do
      scope :by_name, ->(search:) { where("first_name ILIKE :q OR last_name ILIKE :q", q: "%#{search}%") }
      scope :unsearched, ->(search:) { order(:id) }
      scope :nobody, ->(search:) { none }
      scope :with_role, ->(search:, ct_role_id: nil) { by_name(search:).where(ct_role_id:) }

      def self.name = "OptionUser"

      def name_with_email = "#{first_name} (#{email})"
    end
  end
  let(:user) { FactoryBot.create(:user, first_name: "Asha", last_name: "Menon", email: "asha@example.com") }
  let(:post) { FactoryBot.create(:blog_post, user:) }

  before do
    stub_const("OptionUser", option_class)
    truncate_tables!(:users)
  end

  def model_with(**fetch_config)
    Catalyst::Model.new(BlogPost) do
      actions only: %i[index new edit]
      index { filter :user_id, :single_select, fetch_config: {model: "OptionUser", override_search: true, **fetch_config} }
    end
  end

  def problem_with(**fetch_config)
    select = described_class.selects_for(model_with(**fetch_config)).first
    described_class.new(select, post, user:).problem
  end

  it "accepts a select whose search covers its label" do
    expect(problem_with(scope_name: :by_name, title_method: :first_name)).to be_nil
  end

  it "reports the words of a label that the search does not cover" do
    expect(problem_with(scope_name: :by_name, title_method: :name_with_email))
      .to eq('shows "Asha (asha@example.com)", but typing "asha@example.com" does not find it')
  end

  it "reports a select that ignores what is typed" do
    expect(problem_with(scope_name: :unsearched, title_method: :first_name)).to include("its search is not applied")
  end

  it "reports a select with nothing to check" do
    expect(problem_with(scope_name: :nobody, title_method: :first_name)).to start_with("lists no options to check")
  end

  it "reports a blank label" do
    user.update_column(:first_name, "")

    expect(problem_with(scope_name: :by_name, title_method: :first_name)).to include("blank label")
  end

  it "finds an option that is not on the first page of results" do
    FactoryBot.create_list(:user, 11, first_name: "Asha")

    expect(problem_with(scope_name: :by_name, title_method: :first_name)).to be_nil
  end

  it "builds an option when the select lists none yet" do
    select = described_class.selects_for(model_with(scope_name: :by_name, title_method: :first_name)).first
    record = post
    User.update_all(first_name: nil, last_name: nil)
    built = []
    check = described_class.new(select, record, user:) { |klass| built << klass && FactoryBot.create(:user, first_name: "Ravi") }

    expect(check.problem).to be_nil
    expect(built).to eq([OptionUser])
  end

  it "passes the record's own values to dependent fields" do
    leave = Struct.new(:ct_role_id).new(user.ct_role_id)
    select = described_class.selects_for(
      model_with(scope_name: :with_role, title_method: :first_name, dependent_fields: [:ct_role_id])
    ).first

    expect(described_class.new(select, leave, user:).problem).to be_nil
  end

  it "lists a select shared by the new and edit forms once" do
    config = {model: "OptionUser", scope_name: :by_name}
    ct_model = Catalyst::Model.new(BlogPost) do
      actions only: %i[index new edit]
      new { section("Author") { form_field :user_id, input_type: :single_select, fetch_config: config } }
      edit { section("Author") { form_field :user_id, input_type: :single_select, fetch_config: config } }
    end

    expect(described_class.selects_for(ct_model).map(&:id)).to eq(["BlogPost#new form_field :user_id"])
  end

  it "matches a select by its id, its page or its model" do
    select = described_class.selects_for(model_with(scope_name: :by_name)).first

    expect(select.matches?(["BlogPost#index filter :user_id"])).to be(true)
    expect(select.matches?(["BlogPost#index"])).to be(true)
    expect(select.matches?(["BlogPost"])).to be(true)
    expect(select.matches?(["BlogCategory", "BlogPost#new"])).to be(false)
  end
end

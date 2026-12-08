require "rails_helper"

RSpec.describe Catalyst::UserController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  before { truncate_tables!(:users) }

  let(:default_params) { {use_route: "catalyst/users"} }
  let!(:users) { FactoryBot.create_list(:admin_user, 3) }
  let(:user) { users.first }

  before do
    sign_in user
  end

  describe "GET #dashboard_user" do
    before do
      get :dashboard_user, params: default_params
    end

    it "returns an OK status response" do
      expect(response).to have_http_status(:ok)
    end

    it "renders lazy widget frames with concrete widget ids" do
      expect(response.body).to include('loading="lazy"')
      widget_ids = response.body.scan(%r{/catalyst/users/dashboard_user/widget/([a-z0-9_]+)}).flatten
      expect(widget_ids.size).to eq(12)
      expect(widget_ids.uniq.size).to eq(12)
      expect(widget_ids).to all(match(/^[a-z0-9_]+_[0-9a-f]{8}$/))
      frame_ids = response.body.scan(/id="dashboard_widget_([a-z0-9_]+)"/).flatten
      expect(frame_ids).to match_array(widget_ids)
    end
  end

  describe "GET #ct_dashboard_widget" do
    it "renders the widget partial for a valid widget id" do
      get :dashboard_user, params: default_params
      widget_id = response.body[%r{/catalyst/users/dashboard_user/widget/([a-z0-9_]+)}, 1]
      get :ct_dashboard_widget, params: default_params.merge(widget_id:, dashboard_action_name: "dashboard_user")
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("dashboard_widget_#{widget_id}")
    end

    it "renders a stacked bar chart as a JSON option for the chart controller" do
      get :dashboard_user, params: default_params
      widget_id = response.body[%r{/widget/(signups_by_role_[0-9a-f]{8})}, 1]
      get :ct_dashboard_widget, params: default_params.merge(widget_id:, dashboard_action_name: "dashboard_user")

      chart = Nokogiri::HTML.fragment(response.body).at_css("[data-controller='chart']")
      option = JSON.parse(chart["data-chart-option-value"])
      expect(option["series"]).to all(include("type" => "bar", "stack" => "stack"))
      expect(option["series"].pluck("name")).to match_array(users.map(&:ct_role_name).uniq)
      expect(response.body).not_to include("<script")
    end

    def dynamic_section
      Catalyst::Model.find_by(name: "User").available_fields[:dashboard_user]
        .flat_map { |field| field.try(:sections).to_a }
        .find { |section| section.try(:dynamic_fields).present? }
    end

    def widget_body(name)
      get :dashboard_user, params: default_params
      widget_id = response.body[%r{/widget/(#{name}_[0-9a-f]{8})}, 1]
      get :ct_dashboard_widget, params: default_params.merge(widget_id:, dashboard_action_name: "dashboard_user")
      response.body
    end

    def chart_option(body)
      JSON.parse(Nokogiri::HTML.fragment(body).at_css("[data-controller='chart']")["data-chart-option-value"])
    end

    it "draws a chart from a block that returns a grouped count" do
      slices = chart_option(widget_body("users_by_role"))["series"].first["data"]

      expect(slices.to_h { |slice| [slice["name"], slice["value"]] }).to eq(users.group_by(&:ct_role_name).transform_values(&:size))
    end

    it "turns a chart's animation off, or tunes it, from the DSL" do
      expect(chart_option(widget_body("users_by_role"))).to include("animation" => false)
      expect(chart_option(widget_body("signups_by_weekday"))).to include("animationDuration" => 1500, "animationEasing" => "cubicOut")
      expect(chart_option(widget_body("signups_per_month"))).not_to include("animation", "animationDuration")
    end

    it "draws a chart from a block, formatting the dates it returns" do
      option = chart_option(widget_body("signups_per_month"))

      expect(option["xAxis"]["data"]).to eq([Date.current.strftime("%b %Y")])
      expect(option["series"].first["data"]).to eq([users.size])
    end

    it "shows a metric card from a block" do
      body = widget_body("total_users")

      expect(body).to include("Total Users")
      expect(Nokogiri::HTML.fragment(body).at_css(".stats-count").text).to eq(users.size.to_s)
    end

    it "aligns a metric card declared with align:" do
      expect(Nokogiri::HTML.fragment(widget_body("summary_data")).at_css(".ct-metric-card--center")).to be_present
      expect(Nokogiri::HTML.fragment(widget_body("total_users")).at_css(".ct-metric-card--left")).to be_present
    end

    it "shows a trend on a metric card that returns a previous value" do
      card = Nokogiri::HTML.fragment(widget_body("new_users"))

      expect(card.at_css(".stats-count").text).to eq(users.size.to_s)
      expect(card.at_css(".ct-metric-card__comparison").text).to eq("vs. 0 last month")
      expect(card.at_css(".status-tag")).to be_nil
    end

    it "highlights the busiest bar and mutes the others" do
      points = chart_option(widget_body("signups_by_weekday"))["series"].first["data"]
      highlighted = points.select { |point| point.dig("label", "show") }

      expect(highlighted.pluck("value")).to eq([users.size])
      expect((points - highlighted).pluck("itemStyle")).to all(eq("color" => "#e9ecef"))
    end

    it "calls a data method with only the arguments it accepts" do
      expect(chart_option(widget_body("recent_signup_share"))["series"].first["data"].first).to include("value" => 100)
    end

    it "renders a table widget from its source method" do
      get :dashboard_user, params: default_params
      widget_id = response.body[%r{/widget/(recent_activity_[0-9a-f]{8})}, 1]
      get :ct_dashboard_widget, params: default_params.merge(widget_id:, dashboard_action_name: "dashboard_user")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Recent Activity", *users.map(&:email))
    end

    it "keeps table pagination inside the widget frame without advancing the page URL" do
      FactoryBot.create_list(:admin_user, 20)
      get :dashboard_user, params: default_params
      widget_id = response.body[%r{/widget/(recent_activity_[0-9a-f]{8})}, 1]
      get :ct_dashboard_widget, params: default_params.merge(widget_id:, dashboard_action_name: "dashboard_user")

      links = Nokogiri::HTML.fragment(response.body).css("nav.pagination-actions a")
      expect(links).to be_present
      expect(links).to all(satisfy { |link| link["data-turbo-frame"] == "dashboard_widget_#{widget_id}" })
      expect(links).to all(satisfy { |link| link["data-turbo-action"].blank? })
    end

    it "does not mutate the shared dynamic section while rendering" do
      section = dynamic_section
      widgets = section.widgets

      get :dashboard_user, params: default_params
      widget_id = response.body[%r{/widget/(dynamic_total_[0-9a-f]{8})}, 1]
      get :ct_dashboard_widget, params: default_params.merge(widget_id:, dashboard_action_name: "dashboard_user")

      expect(response).to have_http_status(:ok)
      expect(section.widgets).to be(widgets)
      expect(section.widgets).to be_empty
    end

    it "resolves widget ids declared by a dynamic section" do
      get :dashboard_user, params: default_params
      get :dashboard_user, params: default_params
      widget_id = response.body[%r{/widget/(dynamic_total_[0-9a-f]{8})}, 1]
      expect(widget_id).to be_present

      get :ct_dashboard_widget, params: default_params.merge(widget_id:, dashboard_action_name: "dashboard_user")
      expect(response).to have_http_status(:ok)
    end

    it "returns 404 for an unknown widget id" do
      get :ct_dashboard_widget, params: default_params.merge(widget_id: "does_not_exist", dashboard_action_name: "dashboard_user")
      expect(response).to have_http_status(:not_found)
    end

    it "hides dashboard table columns marked viewable: false with d-none" do
      get :dashboard_user, params: default_params
      table_widget = Catalyst::Models::Table.new(:recent_activity, "dashboard_user") do
        column :full_name
        column :email
        column :updated_at, field_type: :date, header: "Last Updated At", viewable: false
      end

      Current.user = user
      Catalyst::Authorization.load_permissions(user)
      rendered = controller.render_to_string(
        partial: "catalyst/main/dashboard_table",
        locals: {table: table_widget, records: users, table_model: User, pagy: nil}
      )

      # main's dashboard table skipped viewable: false columns; the component keeps
      # them in the DOM hidden with d-none instead of rendering them fully visible.
      expect(rendered).to match(/<th class="d-none" data-column-name="updated_at"/)
      expect(rendered).to match(/<td class="d-none" data-column-name="updated_at"/)
      expect(rendered).to match(/<th data-column-name="full_name"/)
      expect(rendered).not_to match(/class="d-none"[^>]*data-column-name="full_name"/)
    ensure
      Current.user = nil
    end
  end
end

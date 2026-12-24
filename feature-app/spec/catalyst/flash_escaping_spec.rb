require "rails_helper"

RSpec.describe "Escaping in flash, toast and alert messages", type: :request do
  let(:user) { catalyst_sign_in }
  let(:markup) { "<b class='from-record'>Bold</b>" }
  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }
  let!(:demo_form) { FactoryBot.create(:demo_form, :draft, name: markup, age: 25, user:) }
  let(:document) { Nokogiri::HTML(response.body) }
  let(:index_path) { catalyst_path(DemoForm, :index) }

  def find_action(name) = Catalyst::Model.find_by(name: "DemoForm").find_action(name)

  def approve(headers = {"Referer" => index_path})
    patch catalyst_path(DemoForm, :approve, demo_form), headers:
  end

  def expect_escaped(scope)
    expect(document.css(scope).text).to include(markup)
    expect(document.css("#{scope} .from-record")).to be_empty
  end

  describe "custom action messages" do
    def stub_success_message(**message)
      allow(find_action(:approve)).to receive(:success_message).and_return(->(_record) { message })
    end

    it "escapes record data in a toast" do
      stub_success_message(header: "Approved #{markup}", body: "#{markup} was approved", icon: "fa fa-star")
      approve
      follow_redirect!

      expect_escaped(".toast-body")
      expect(document.css(".toast-body i.fa.fa-star")).to be_present
    end

    it "escapes record data in a banner" do
      allow(find_action(:approve)).to receive(:alert_type).and_return(:banner)
      stub_success_message(header: "Approved #{markup}", body: "#{markup} was approved", icon: "fa fa-star")
      approve
      follow_redirect!

      banner = "[data-behaviour='action-alerts-container'] .alert.theme-success"
      expect_escaped("#{banner} .alert-banner-header")
      expect_escaped("#{banner} .alert-banner-text")
      expect(document.css("#{banner} .alert-banner-icon[aria-hidden='true'] i.fa-star")).to be_present
    end

    it "renders markup built with tag helpers" do
      stub_success_message(body: ActionController::Base.helpers.link_to("Open", "/catalyst/demo_forms", class: "toast-link"))
      approve
      follow_redirect!

      expect(document.css(".toast-body a.toast-link[href='/catalyst/demo_forms']").text).to eq("Open")
    end

    it "escapes record data in a custom error message" do
      allow_any_instance_of(DemoForm).to receive(:update!).and_raise("failed")
      allow(find_action(:approve)).to receive(:error_message).and_return(->(record, _error) { {header: record.name, body: record.name} })
      approve(turbo_stream)

      expect(response.body).not_to include(markup)
      expect(response.body).to include("&lt;b class=")
    end

    it "lists escaped exception messages" do
      allow_any_instance_of(DemoForm).to receive(:update!).and_raise(markup)
      approve
      follow_redirect!

      expect_escaped(".toast-body ul li")
    end
  end

  it "lists escaped errors of a bulk action" do
    allow_any_instance_of(DemoForm).to receive(:update!).and_raise(markup)
    post catalyst_path(DemoForm, :bulk_status_update), params: {selected_ids: demo_form.id, demo_form: {status: "published"}},
      headers: {"Referer" => index_path}

    expect(flash.to_h.values.join).not_to include(markup)
  end

  describe "deleting a record" do
    before do
      allow_any_instance_of(DemoForm).to receive(:destroy) { |record| record.errors.add(:base, markup) && false }
    end

    it "escapes the error in a toast" do
      delete catalyst_path(DemoForm, :destroy, demo_form), headers: {"Referer" => index_path}
      follow_redirect!

      expect_escaped(".toast-body")
    end

    it "escapes the error in the show page banner" do
      delete catalyst_path(DemoForm, :destroy, demo_form), params: {from_action: "show"}
      follow_redirect!

      expect_escaped(".alert.theme-danger .alert-banner-text")
    end
  end

  it "escapes the message of an exception raised while saving" do
    allow(Catalyst::Authorization).to receive(:save_within_scope).and_raise(Catalyst::NotAuthorizedError, markup)
    blog_post = FactoryBot.create(:blog_post)
    patch catalyst_path(BlogPost, :update, blog_post), params: {blog_post: {title: "New"}}, headers: {"Referer" => index_path}
    follow_redirect!

    expect_escaped(".toast-body")
  end

  it "keeps the link to a record created with submit and add another" do
    post catalyst_path(BlogCategory, :create), headers: {"Referer" => index_path},
      params: {blog_category: {name: "Another Category"}, commit_action: "submit_and_add_another"}
    follow_redirect!

    expect(document.css(".toast-body a.toast-link[target='_blank']").text).to eq("View now.")
  end

  it "escapes validation errors next to a form field" do
    allow_any_instance_of(DemoForm).to receive(:valid?) { |record| record.errors.add(:name, markup) && false }
    patch catalyst_path(DemoForm, :update, demo_form), params: {demo_form: {name: "New"}}

    expect_escaped(".invalid-feedback")
  end
end

RSpec.describe "Flash views", type: :view do
  let(:link) { "Created. <a class='toast-link' href='/x' target='_blank'>View now.</a>" }
  let(:unsafe) { "<img src='x' onerror='run()'><a href='javascript:run()'>Open</a><br>Done" }

  before { view.extend(Catalyst::ViewHelpers) }

  def expect_safe(html)
    expect(html).to include("Done")
    expect(html).to include("<br>")
    expect(html).not_to match(/<img|onerror|javascript:/)
  end

  it "keeps basic markup and removes the rest from toasts" do
    expect(view.toast_message(link, "success")).to have_css(".toast-body a.toast-link[href='/x'][target='_blank']", text: "View now.")
    expect_safe(view.toast_message(unsafe, "alert"))
  end

  it "sanitizes sign-in page messages" do
    allow(view).to receive_messages(alert: unsafe, notice: link)
    render partial: "layouts/shared/error_messages"

    expect_safe(rendered)
    expect(rendered).to have_css(".notice a.toast-link")
  end

  it "sanitizes action banners" do
    flash[:custom_action_error] = unsafe
    assign(:ar_object, nil)
    render partial: "catalyst/main/alerts", locals: {alert_class: nil}

    expect_safe(rendered)
  end

  it "sanitizes kanban banners" do
    flash[:custom_action_success] = unsafe
    kanban = Struct.new(:column_count, :data, :group_column).new({}, {}, "status")
    assign(:model, double(ar_model: double(statuses: {}, defined_enums: {"status" => {}})))
    assign(:ar_object, kanban)
    params[:kanban_column_name] = "status"
    allow(view).to receive(:ct_path).and_return("/")
    render partial: "catalyst/main/kanban"

    expect_safe(rendered)
  end

  it "sanitizes the static layout's messages" do
    flash[:alert] = unsafe
    allow(view).to receive(:hotwire_native_app?).and_return(false)
    render template: "catalyst/static/error_403", layout: "layouts/static"

    expect_safe(rendered)
  end
end

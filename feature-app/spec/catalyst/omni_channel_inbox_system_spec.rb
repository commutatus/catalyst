require "rails_helper"

RSpec.describe "Omni-channel inbox UI", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:omni_config) { Catalyst.config.omni_channel }

  def create_message(conversation, direction:, body:, at:, status: nil, **attributes)
    conversation.ct_messages.create!(
      direction: direction, channel: conversation.channel,
      provider: (conversation.email? ? :postmark : :twilio),
      status: status || ((direction == :inbound) ? :received : :delivered),
      body_text: body, created_at: at, **attributes
    )
  end

  let!(:sms_conversation) do
    Catalyst::Conversation.create!(channel: :sms, identifier: "+14155550101", sender_identifier: "+19295550118",
      last_message_at: 5.minutes.ago).tap do |conversation|
      create_message(conversation, direction: :outbound, body: "We will be ready between 6:15pm-6:20pm.", at: 20.minutes.ago)
      create_message(conversation, direction: :inbound, body: "Hey!", at: 10.minutes.ago)
      create_message(conversation, direction: :inbound, body: "I have arrived at the meeting spot", at: 9.minutes.ago)
      create_message(conversation, direction: :outbound, body: "Thank you.", at: 5.minutes.ago, status: :sent)
    end
  end

  let!(:email_conversation) do
    Catalyst::Conversation.create!(channel: :email, identifier: "roy@example.com",
      sender_identifier: "support@example.com", subject: "Application status", last_message_at: 1.day.ago).tap do |conversation|
      create_message(conversation, direction: :inbound, subject: "Application status",
        body: "Hi, I need help with my application.\n\nRegards,\nRoy", at: 1.day.ago)
      create_message(conversation, direction: :outbound, body: "We are looking into it.", at: 1.day.ago + 1.minute,
        status: :failed, failure_reason: "Inactive recipient")
    end
  end

  let!(:group_conversation) do
    Catalyst::Conversation.create!(channel: :email, identifier: "group", is_group: true, group_key: "email-test",
      sender_identifier: "support@example.com", subject: "Quarterly review", last_message_at: 2.days.ago).tap do |conversation|
      conversation.add_participants!(%w[liam@example.com noah@example.com])
      create_message(conversation, direction: :inbound, body: "Sharing the agenda.", at: 2.days.ago,
        from_identifier: "liam@example.com")
      conversation.post_system_event!("theresa@example.com", :removed)
    end
  end

  around do |example|
    original = %i[enabled channels providers default_provider sender_identities].index_with { |key| omni_config.public_send(key) }
    omni_config.enabled = true
    omni_config.channels = %i[email sms]
    omni_config.providers = {email: {postmark: {}}, sms: {twilio: {}}}
    omni_config.default_provider = {email: :postmark, sms: :twilio}
    omni_config.sender_identities = {
      email: [{label: "Support", identifier: "support@example.com"}],
      sms: [{label: "Support", identifier: "+19295550118"}]
    }
    example.run
  ensure
    original.each { |key, value| omni_config.public_send(:"#{key}=", value) }
  end

  before do
    login_as(user)
    page.driver.browser.manage.window.resize_to(1440, 900)
  end

  it "lists conversations with channel filters and unread badges" do
    visit "/catalyst/omni_channel/inbox"

    within(".cm-omni-inbox__list-pane") do
      expect(page).to have_css(".chip", text: "All")
      expect(page).to have_css(".chip", text: "Email")
      expect(page).to have_css(".chip", text: "SMS")
      expect(page).to have_css(".cm-omni-inbox__row", count: 3)
      expect(page).to have_css(".cm-omni-inbox__row .badge", text: "2")
    end
    expect(page).to have_css(".cm-omni-inbox__empty .chip", text: "Email")
  end

  it "shows an SMS thread with bubbles, statuses and the composer" do
    visit "/catalyst/omni_channel/inbox"
    find(".cm-omni-inbox__row", text: "+14155550101").click

    within(".cm-omni-inbox__thread") do
      expect(page).to have_css(".cm-omni-inbox__thread-title", text: "+14155550101")
      expect(page).not_to have_css(".nav-underline")
      expect(page).to have_css(".cm-omni-inbox__bubble--outbound", text: "Thank you.")
      expect(page).to have_css(".cm-omni-inbox__bubble--inbound", text: "Hey!")
      expect(page).to have_css(".cm-omni-inbox__meta", text: "Sent")
      expect(page).to have_css(".cm-omni-inbox__composer", text: "From:")
      expect(page).to have_button("Send")
    end
  end

  it "shows an email thread with a failed message and the email composer" do
    visit "/catalyst/omni_channel/inbox"
    find(".cm-omni-inbox__row", text: "roy@example.com").click

    within(".cm-omni-inbox__thread") do
      expect(page).to have_css(".cm-omni-inbox__failure", text: "Inactive recipient")
      expect(page).to have_link("Retry")
      expect(page).to have_button("CC")
      expect(page).to have_button("BCC")
      expect(page).to have_css(".cm-omni-inbox__composer", text: "Subject:")
      expect(page).to have_link("Start new email")
    end
  end

  it "shows a group email with members menu and system events" do
    visit "/catalyst/omni_channel/inbox"
    find(".cm-omni-inbox__row", text: "Quarterly review").click

    within(".cm-omni-inbox__thread") do
      expect(page).to have_css(".cm-omni-inbox__thread-title", text: "Quarterly review")
      expect(page).to have_css(".cm-omni-inbox__system-event", text: "theresa@example.com was removed from this thread")
      expect(page).to have_css(".cm-omni-inbox__sender", text: "liam@example.com")
      expect(page).not_to have_css(".cm-omni-inbox__composer", text: "Subject:")
      click_button "Members"
      expect(page).to have_css(".menu-header", text: "Members")
      expect(page).to have_css(".menu-text", text: "noah@example.com")
    end
  end

  it "opens the new message composer for each channel" do
    visit "/catalyst/omni_channel/inbox"
    click_link "New message"

    within(".cm-omni-inbox__thread-pane") do
      expect(page).to have_css(".cm-omni-inbox__thread-title", text: "New message")
      expect(page).to have_css(".cm-omni-inbox__composer", text: "Subject:")
      click_link "SMS"
      expect(page).not_to have_css(".cm-omni-inbox__composer", text: "Subject:")
      expect(page).to have_css(".cm-omni-inbox__composer", text: "To:")
    end
  end

  it "filters the list by channel chip" do
    visit "/catalyst/omni_channel/inbox"
    expect(page).to have_css(".cm-omni-inbox__row", count: 3)

    find(".cm-omni-inbox__list-pane .chip", text: "SMS").click

    expect(page).to have_css(".cm-omni-inbox__row", count: 1)
    expect(page).to have_css(".cm-omni-inbox__row", text: "+14155550101")
    expect(page).to have_css(".cm-omni-inbox__list-pane .chip.active", text: "SMS")
  end

  it "removes the checked members from a group" do
    visit "/catalyst/omni_channel/inbox"
    find(".cm-omni-inbox__row", text: "Quarterly review").click

    within(".cm-omni-inbox__thread") do
      click_button "Members"
      click_button "Remove members"
      expect(page).to have_button("Confirm", disabled: true)
      find("label.menu-item", text: "noah@example.com").click
      click_button "Confirm"
      expect(page).to have_css(".cm-omni-inbox__system-event", text: "noah@example.com was removed from this thread")
    end
    expect(group_conversation.reload.participant_identifiers).to eq(["liam@example.com"])
  end

  it "adds members from the add member dialog" do
    visit "/catalyst/omni_channel/inbox"
    find(".cm-omni-inbox__row", text: "Quarterly review").click

    within(".cm-omni-inbox__thread") do
      click_button "Members"
      click_button "Add members"
    end
    within("dialog[open]") do
      fill_in "Email addresses", with: "ava@example.com, ben@example.com"
      click_button "Add"
    end

    expect(page).to have_css(".cm-omni-inbox__system-event", text: "ben@example.com was added to this thread")
    expect(group_conversation.reload.participant_identifiers).to include("ava@example.com", "ben@example.com")
  end

  it "adds and removes recipient chips in the email composer" do
    visit "/catalyst/omni_channel/inbox"
    click_link "New message"

    within(".cm-omni-inbox__composer") do
      find("input[aria-label='Add recipient']").send_keys("ava@example.com", :enter)
      expect(page).to have_css(".chip", text: "ava@example.com")
      expect(page).to have_field("to[]", type: :hidden, with: "ava@example.com")

      find("button[aria-label='Remove ava@example.com']").click
      expect(page).not_to have_css(".chip", text: "ava@example.com")
      expect(page).not_to have_field("to[]", type: :hidden, with: "ava@example.com")
    end
  end
end

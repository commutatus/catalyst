require "rails_helper"

RSpec.describe Catalyst::UI::InlineEdit::Component do
  let(:base_args) do
    {url: "/catalyst/jobs/1", field_name: "title", model_name: "Job", action_name: "index", param_key: "job",
     label: "Title", display: "Platform Engineer", saved_value: "Platform Engineer"}
  end

  it "wires the root to the inline-edit controller with the save details" do
    render_inline(described_class.new(**base_args, type: :input))

    root = page.find(".inline-edit.inline-edit--input")
    expect(root["data-controller"]).to eq("inline-edit")
    expect(root["data-inline-edit-url-value"]).to eq("/catalyst/jobs/1")
    expect(root["data-inline-edit-action-value"]).to eq("index")
    expect(root["data-inline-edit-saved-value"]).to eq("Platform Engineer")
  end

  it "renders a text editor with save and cancel buttons for input fields" do
    render_inline(described_class.new(**base_args, type: :input))

    expect(page).to have_css(".inline-edit__trigger[data-action='inline-edit#open']", text: "Platform Engineer")
    expect(page).to have_css(".inline-edit__editor input.form-control[value='Platform Engineer']", visible: :all)
    expect(page).to have_css("button[aria-label='Save']", visible: :all)
    expect(page).to have_css("button[aria-label='Cancel']", visible: :all)
  end

  it "keeps line breaks in the textarea editor" do
    render_inline(described_class.new(**base_args, type: :textarea, saved_value: "First\nSecond"))

    expect(page.find("textarea.form-control", visible: :all).value).to eq("First\nSecond")
    expect(page).to have_css(".inline-edit__hint kbd", text: "Shift+Enter", visible: :all)
  end

  it "renders a number input when asked" do
    render_inline(described_class.new(**base_args, type: :input, input_type: :number, step: 1, saved_value: "35"))

    expect(page).to have_css("input[type='number'][step='1'][value='35']", visible: :all)
  end

  it "lists dropdown options with the current one selected" do
    render_inline(described_class.new(**base_args, type: :dropdown, saved_value: "open",
      options: [{value: "draft", label: "Draft", selected: false}, {value: "open", label: "Open", selected: true}]))

    expect(page).to have_css(".inline-edit__trigger[data-bs-toggle='menu']")
    expect(page).to have_css("[role='option'][data-value='draft'][aria-selected='false']", text: "Draft")
    expect(page).to have_css("[role='option'].selected[data-value='open'][aria-selected='true']", text: "Open")
  end

  it "renders a switch for toggles, checked from the saved value" do
    render_inline(described_class.new(**base_args, type: :toggle, display: "Yes", saved_value: "true"))

    expect(page).to have_css(".inline-edit__switch-item input[type='checkbox'][checked]")
    expect(page).to have_css(".inline-edit__switch-state", text: "Yes")
  end

  it "escapes plain-text display values" do
    render_inline(described_class.new(**base_args, type: :input, display: "<img src=x onerror=alert(1)>"))

    expect(page).to have_no_css(".inline-edit__value img")
    expect(page).to have_css(".inline-edit__value", text: "<img src=x onerror=alert(1)>")
  end

  it "rejects unknown editor types" do
    expect { described_class.new(**base_args, type: :slider) }.to raise_error(ArgumentError, /type must be one of/)
  end
end

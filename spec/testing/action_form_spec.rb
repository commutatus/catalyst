require "rails_helper"

RSpec.describe Catalyst::Testing::ActionForm do
  def form(fields, &) = described_class.new(%(<form action="/run">#{fields}</form>), "/run", &)

  it "keeps existing values and fills the empty ones" do
    fields = <<~HTML
      <input type="hidden" name="_method" value="patch">
      <input type="text" name="trip[name]" value="Pune">
      <textarea name="trip[note]"></textarea>
      <input type="email" name="trip[email]">
      <input type="hidden" name="trip[urgent]" value="0"><input type="checkbox" name="trip[urgent]" value="1">
      <input type="radio" name="trip[kind]" value="road"><input type="radio" name="trip[kind]" value="rail">
      <select name="trip[status]"><option value="">Pick</option><option value="open">Open</option></select>
      <div data-datepicker-mode-value="date"><input type="hidden" name="trip[on]"></div>
      <template><input name="trip[stops][NEW][city]"></template>
    HTML

    expect(form(fields).params).to eq("trip" => {
      "name" => "Pune", "note" => "Sample text", "email" => "person@example.com", "urgent" => "0", "kind" => "road",
      "status" => "open", "on" => Date.current.to_s
    })
  end

  it "recognises a kind of value by a word of the field's name" do
    fields = %w[phone_number hotel].map { |name| %(<input type="text" name="trip[#{name}]">) }.join

    expect(form(fields).params).to eq("trip" => {"phone_number" => "9876543210", "hotel" => "Sample text"})
  end

  it "asks a remote select for its options, with the fields it depends on" do
    fields = <<~HTML
      <input type="text" name="trip[city]" value="Pune">
      <div class="ct-combobox"><input type="hidden" name="trip[route_id]">
        <button data-select-fetch-url-value="/options" data-select-dependent-fields-value='{"city":"trip[city]"}'></button></div>
    HTML
    asked = nil
    filled = form(fields) { |url, params| (asked = [url, params]) && [["Mumbai", 7]] }

    expect(filled.params).to eq("trip" => {"city" => "Pune", "route_id" => "7"})
    expect(asked).to eq(["/options", {"city" => "Pune"}])
  end

  it "names the required fields it cannot fill" do
    expect(form(%(<input type="file" name="trip[proof]" data-ct-required="true">)).unfilled).to eq(["trip[proof]"])
  end
end

require "rails_helper"

RSpec.describe "Escaping of record data in fields", type: :helper do
  let(:html) { %(<img src="x" onerror="alert(1)">) }

  before { helper.extend(Catalyst::ViewHelpers, Catalyst::ApplicationHelper) }

  def render_field(value, **options)
    field = Catalyst::Models::Field.new(:value, options)
    helper.show_field_value(Struct.new(:id, :value).new(1, value), field)
  end

  describe ":link fields" do
    def link(url, **options) = Capybara.string(render_field(url, field_type: :link, **options))

    it "escapes link_text" do
      helper.define_singleton_method(:record_title) { |_record, _field_name| %(<img src="x">) }

      expect(link("https://example.com", link_text: :record_title)).to have_link('<img src="x">', href: "https://example.com")
      expect(link("https://example.com", link_text: html)).to have_no_css("img")
    end

    it "keeps markup built with tag helpers" do
      helper.define_singleton_method(:icon_text) { |_record, _field_name| safe_join(["Open ", tag.i(class: "fa")]) }

      expect(link("https://example.com", link_text: :icon_text)).to have_css("a i.fa")
    end

    it "links http, https, mailto, tel and relative URLs" do
      ["http://example.com", "HTTPS://example.com/a:b", "mailto:a@example.com", "tel:+123", "/posts/1?at=10:30", "#top"].each do |url|
        expect(link(url)).to have_css("a[href='#{url}']", text: url)
      end
    end

    it "shows other URLs as plain text" do
      ["javascript:alert(1)", "JavaScript:alert(1)", " javascript:alert(1)", "java\tscript:alert(1)", "java\nscript:alert(1)",
        "\u0001javascript:alert(1)", "data:text/html,hi", "vbscript:x"].each do |url|
        expect(render_field(url, field_type: :link)).to eq(url)
        expect(render_field(url, field_type: :link, link_text: "View")).to eq("View")
      end
    end
  end

  describe ":rich_text fields" do
    it "sanitizes a plain text column and keeps its formatting" do
      value = "<p class='note'>Hi <strong>you</strong></p><table><thead><tr><th>A</th></tr></thead></table>#{html}<a href='javascript:alert(1)'>go</a>"

      [true, false].each do |for_show_page|
        field = Catalyst::Models::Field.new(:value, {field_type: :rich_text})
        rendered = Capybara.string(helper.show_field_value(Struct.new(:id, :value).new(1, value), field, for_show_page:))

        expect(rendered).to have_css(".lexxy-content p.note strong", text: "you").and have_css("table thead th", text: "A")
        expect(rendered).to have_no_css("[onerror], [href]")
      end
    end

    it "renders Action Text content" do
      form = DemoForm.new(content: "<p>Hi <strong>you</strong></p>")

      expect(Capybara.string(helper.show_field_value(form, Catalyst::Models::Field.new(:content, {field_type: :rich_text}))))
        .to have_css("strong", text: "you")
    end
  end

  it "keeps the icons in the file export links" do
    columns = Catalyst::Model.find_by(name: "Catalyst::FileExport").available_fields[:index].select { |column| column.field_type == :link }

    expect(columns.size).to eq(2)
    columns.each do |column|
      expect(Capybara.string(render_field("https://example.com", field_type: :link, link_text: column.link_text))).to have_css("a i.fa")
    end
  end

  it "does not link an unsafe record URL in the email log" do
    helper.extend(Catalyst::CtEmailLogHelper)
    log = Catalyst::EmailLog.new(record_id: 7, record_url: "javascript:alert(1)")

    expect(helper.ct_email_log_record_display(log, :record_url)).to eq("7")
  end
end

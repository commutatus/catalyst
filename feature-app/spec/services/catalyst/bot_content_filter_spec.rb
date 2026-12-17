require "rails_helper"

RSpec.describe Catalyst::BotContentFilter do
  before do
    allow(Rails.application.credentials).to receive(:[]).and_call_original
    allow(Rails.application.credentials).to receive(:[]).with(:be_url).and_return("https://app.example.com")
  end

  def filter(html) = described_class.call(html)

  it "removes media from other sites and keeps the app's own" do
    html = filter(<<~HTML)
      <img src="https://outside.example/a.png"><img src="//outside.example/b.png"><img>
      <video src="https://outside.example/c.mp4"></video><iframe src="https://outside.example"></iframe>
      <img src="/rails/active_storage/blobs/1/own.png" srcset="https://outside.example/d.png">
    HTML

    expect(html).not_to include("outside.example")
    expect(Nokogiri::HTML.fragment(html).css("img").pluck("src")).to eq(["/rails/active_storage/blobs/1/own.png"])
  end

  it "removes attributes that can load a URL" do
    html = filter('<p style="background: url(https://outside.example/a.png)">Text</p>')

    expect(html).to eq("<p>Text</p>")
  end

  it "opens the app's own links in a new tab without a referrer" do
    ["https://app.example.com/catalyst/users/1", "/catalyst/users/1?tab=a#top"].each do |url|
      link = Nokogiri::HTML.fragment(filter(%(<a href="#{url}">View</a>))).at_css("a")

      expect(link.to_h).to eq("href" => url, "target" => "_blank", "rel" => "noopener noreferrer nofollow")
    end
  end

  it "shows links to other sites as text with the full URL" do
    expect(filter('<a href="https://outside.example/?q=1"><b>Report</b></a>'))
      .to eq("<b>Report</b> (https://outside.example/?q=1)")
    expect(filter('<a href="https://outside.example/">https://outside.example/</a>')).to eq("https://outside.example/")
    expect(filter('<a href="mailto:a@example.com">a@example.com</a>')).to eq("a@example.com")
  end

  it "does not add markup from the URL" do
    html = filter('<a href="https://outside.example/&lt;img src=x&gt;">Report</a>')

    expect(Nokogiri::HTML.fragment(html).css("img, a")).to be_empty
  end

  [
    "//outside.example", "/\\outside.example", "/\t/outside.example", "\\\\outside.example", "https:outside.example",
    "https://app.example.com@outside.example", "https://app.example.com.outside.example",
    "https://outside.example\\@app.example.com", "javascript:void(0)", "data:text/html,x", " https://outside.example"
  ].each do |url|
    it "does not link to #{url.inspect}" do
      html = filter(%(<a href="#{url}">Report</a>))

      expect(Nokogiri::HTML.fragment(html).css("a")).to be_empty
    end
  end

  it "links to hosts the app trusts" do
    allow(Catalyst.config).to receive(:catalyst_ai_trusted_link_hosts).and_return(["Docs.example.com"])

    expect(filter('<a href="https://docs.example.com/a">Docs</a>')).to include('href="https://docs.example.com/a"')
    expect(filter('<a href="https://other.example.com/a">Docs</a>')).not_to include("href")
  end

  it "does not change content it has already filtered" do
    once = filter('<p><a href="https://outside.example">Report</a> <a href="/catalyst">Home</a></p>')

    expect(filter(once)).to eq(once)
  end
end

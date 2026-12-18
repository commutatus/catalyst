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

  it "keeps links to other sites and shows their host" do
    link = Nokogiri::HTML.fragment(filter('<a href="https://Outside.example/?q=1"><b>Report</b></a>')).at_css("a")

    expect(link.text).to eq("Report (outside.example)")
    expect(link.to_h).to eq("href" => "https://Outside.example/?q=1", "target" => "_blank",
      "rel" => "noopener noreferrer nofollow")
  end

  it "shows the real host when the link text names another one" do
    html = filter('<a href="https://app.example.com.outside.example/">https://app.example.com/</a>')

    expect(Nokogiri::HTML.fragment(html).at_css("a").text).to eq("https://app.example.com/ (app.example.com.outside.example)")
  end

  it "does not add the host when the link text is the URL" do
    html = filter('<a href="https://outside.example/">https://outside.example/</a>')

    expect(Nokogiri::HTML.fragment(html).at_css("a").text).to eq("https://outside.example/")
  end

  it "shows links that are not plain http(s) as text" do
    expect(filter('<a href="mailto:a@example.com">a@example.com</a>')).to eq("a@example.com")
    expect(filter('<a href="ftp://outside.example/a">File</a>')).to eq("File (ftp://outside.example/a)")
  end

  it "does not add markup from the URL" do
    html = filter('<a href="ftp://outside.example/&lt;img src=x&gt;">Report</a>')

    expect(Nokogiri::HTML.fragment(html).css("img, a")).to be_empty
  end

  [
    "//outside.example", "/\\outside.example", "/\t/outside.example", "\\\\outside.example", "https:outside.example",
    "https://app.example.com@outside.example",
    "https://outside.example\\@app.example.com", "javascript:void(0)", "data:text/html,x", " https://outside.example"
  ].each do |url|
    it "does not link to #{url.inspect}" do
      html = filter(%(<a href="#{url}">Report</a>))

      expect(Nokogiri::HTML.fragment(html).css("a")).to be_empty
    end
  end

  it "treats hosts the app trusts as its own" do
    allow(Catalyst.config).to receive(:catalyst_ai_trusted_link_hosts).and_return(["Docs.example.com"])

    html = filter('<img src="https://docs.example.com/a.png"><a href="https://docs.example.com/a">Docs</a>')

    expect(Nokogiri::HTML.fragment(html).at_css("img")["src"]).to eq("https://docs.example.com/a.png")
    expect(Nokogiri::HTML.fragment(html).at_css("a").text).to eq("Docs")
  end

  it "does not change content it has already filtered" do
    once = filter('<p><a href="https://outside.example">Report</a> <a href="ftp://outside.example">File</a> ' \
      '<a href="/catalyst">Home</a></p>')

    expect(filter(once)).to eq(once)
  end
end

require "rails_helper"

RSpec.describe "catalyst/workflows/_report" do
  let(:report) do
    {
      "intro" => "This week's posts", "model_name" => "Blog Posts", "total_count" => 1_500, "generated_at" => "Thu 10 Dec",
      "columns" => [%w[title Title], %w[author Author]],
      "rows" => [
        {"values" => {"title" => "Linked post", "author" => "Asha"}, "url" => "https://example.com/posts/1"},
        {"values" => {"title" => "", "author" => "Ravi"}, "url" => nil}
      ]
    }
  end

  def render_report(**locals)
    Capybara.string(ApplicationController.render(partial: "catalyst/workflows/report", locals: {report:, **locals}))
  end

  it "renders an inline-styled table for email, linking the first column" do
    html = render_report

    expect(html).to have_css("p", text: "This week's posts")
    expect(html).to have_css("strong", text: "1,500 Blog Posts found")
    expect(html).to have_css("th[style*='background']", text: "Title")
    expect(html).to have_link("Linked post", href: "https://example.com/posts/1")
    expect(html).to have_css("td", text: "View")
    expect(html).to have_text("Showing the first 2 of 1,500.")
    expect(html).to have_no_css("[class]")
  end

  it "renders a list without a table for rich text" do
    html = render_report(layout: :list)

    expect(html).to have_no_css("table")
    expect(html).to have_css("li", text: "Linked post — Author: Asha")
  end

  it "says so when nothing matched" do
    report.merge!("rows" => [], "total_count" => 0)

    expect(render_report).to have_text("Nothing matched this time.")
  end
end

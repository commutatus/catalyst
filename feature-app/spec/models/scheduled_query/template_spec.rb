require "rails_helper"

RSpec.describe Catalyst::ScheduledQuery::Template do
  let(:results) { [{"pagination" => {"total_count" => 2}, "data" => [{"email" => "a@x.com"}, {"email" => "<b@x.com>"}]}] }
  let(:template) { described_class.new(results) }

  it "fills placeholders anywhere in nested arguments" do
    rendered = template.render({"subject" => "{{steps.1.pagination.total_count}} users", "filters" => {"email" => "{{ steps.1.data.0.email }}"}})

    expect(rendered).to eq({"subject" => "2 users", "filters" => {"email" => "a@x.com"}})
  end

  it "escapes values and joins lines with <br> in HTML arguments only" do
    rendered = template.render({"body" => "<p>{{steps.1.data.1.email}}</p>", "subject" => "{{steps.1.data.1.email}}"}, html_keys: %w[body])

    expect(rendered).to eq({"body" => "<p>&lt;b@x.com&gt;</p>", "subject" => "<b@x.com>"})
  end

  it "leaves text without placeholders and non-strings alone" do
    expect(template.render({"per_page" => 5, "subject" => "Hi"})).to eq({"per_page" => 5, "subject" => "Hi"})
  end

  it "raises for steps that have not run yet" do
    expect { template.render({"subject" => "{{steps.2.total}}"}) }.to raise_error(Catalyst::Error, /has not run yet/)
  end

  describe "formatting" do
    it "shows each record by a readable label, falling back to its id" do
      results = [{"data" => [{"id" => 1, "name" => "Ann", "email" => "a@x.com"}, {"id" => 2, "email" => "b@x.com"}, {"id" => 3}]}]

      expect(described_class.new(results).render({"body" => "{{steps.1.data}}"})).to eq({"body" => "Ann\nb@x.com\n#3"})
    end

    it "caps long lists and leaves missing paths blank" do
      results = [{"data" => Array.new(52) { |i| {"name" => "User #{i}"} }}]
      lines = described_class.new(results).render({"body" => "{{steps.1.data}}", "subject" => "[{{steps.1.nope}}]"})

      expect(lines["body"].lines.size).to eq(51)
      expect(lines["body"]).to end_with("…and 2 more")
      expect(lines["subject"]).to eq("[]")
    end
  end
end

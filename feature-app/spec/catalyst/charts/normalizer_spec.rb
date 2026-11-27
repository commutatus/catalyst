require "rails_helper"

RSpec.describe Catalyst::Charts::Normalizer do
  def rows(data, **)
    described_class.rows(data, **)
  end

  it "turns a hash into label and value pairs" do
    expect(rows({"Open" => 3, "Done" => 5})).to eq([["Open", 3], ["Done", 5]])
  end

  it "turns a two-key grouped count into one named series per first key" do
    grouped = {["Paid", "Jan"] => 1, ["Free", "Jan"] => 2, ["Paid", "Feb"] => 3}

    expect(rows(grouped)).to eq([
      {name: "Paid", data: {"Jan" => 1, "Feb" => 3}},
      {name: "Free", data: {"Jan" => 2}}
    ])
  end

  it "rejects data grouped by more than two things" do
    expect { rows({%w[a b c] => 1}) }.to raise_error(ArgumentError, /at most two/)
  end

  it "leaves pairs and named series as they are" do
    expect(rows([["Open", 3]])).to eq([["Open", 3]])
    expect(rows([{name: "Paid", data: {"Jan" => 1}}])).to eq([{name: "Paid", data: {"Jan" => 1}}])
  end

  it "wraps a single number" do
    expect(rows(72)).to eq([72])
  end

  describe "labels" do
    it "formats dates, with a format of your choice" do
      expect(rows({Date.new(2026, 5, 1) => 1})).to eq([["01 May 2026", 1]])
      expect(rows({Date.new(2026, 5, 1) => 1}, date_format: "%b %Y")).to eq([["May 2026", 1]])
    end

    it "names a missing key Other" do
      expect(rows({nil => 4})).to eq([["Other", 4]])
    end

    it "humanises symbols and snake_case strings such as enum values" do
      expect(rows({:in_progress => 1, "on_hold" => 2})).to eq([["In progress", 1], ["On hold", 2]])
    end

    it "leaves ordinary strings alone" do
      expect(rows({"iOS" => 1, "admin" => 2})).to eq([["iOS", 1], ["admin", 2]])
    end

    it "tidies the labels of grouped and named series too" do
      expect(rows({[:in_progress, nil] => 1})).to eq([{name: "In progress", data: {"Other" => 1}}])
      expect(rows([{name: :on_hold, data: {nil => 2}}])).to eq([{name: "On hold", data: {"Other" => 2}}])
    end
  end

  describe "ordering" do
    it "sorts comparable keys before labelling so a series missing early entries stays chronological" do
      grouped = {["A", Date.new(2026, 2)] => 1, ["A", Date.new(2026, 3)] => 2, ["B", Date.new(2026, 1)] => 3}

      expect(rows(grouped)).to eq([
        {name: "A", data: {"01 Feb 2026" => 1, "01 Mar 2026" => 2}},
        {name: "B", data: {"01 Jan 2026" => 3}}
      ])
      expect(rows([{name: "A", data: {Date.new(2026, 2) => 1, Date.new(2026, 1) => 3}}]))
        .to eq([{name: "A", data: {"01 Jan 2026" => 3, "01 Feb 2026" => 1}}])
      expect(rows({2 => "b", 1 => "a"})).to eq([[1, "a"], [2, "b"]])
    end

    it "keeps the given order for keys with no natural order" do
      expect(rows({"Feb" => 1, "Jan" => 2})).to eq([["Feb", 1], ["Jan", 2]])
    end
  end
end

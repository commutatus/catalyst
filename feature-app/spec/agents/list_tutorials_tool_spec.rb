require "rails_helper"

RSpec.describe ListTutorialsTool do
  after { Current.reset }

  def tours_for(role)
    Current.user = Catalyst::Testing.create_user(ct_role: role)
    described_class.new.call
  end

  it "lists the tours the user can take, each with a link that starts it" do
    tours = tours_for(Catalyst::Testing.full_access_role)

    saved_views = tours.find { |tour| tour[:title] == "Saved Views" }
    expect(saved_views).to include(category: "The basics", url: "/catalyst/ct_roles?ct_tour=saved-views",
      steps: ["Save this view", "Name your view"])
    expect(tours.pluck(:title)).not_to include("Scheduled Queries")
  end

  it "leaves out tours of pages the user's role can't open" do
    expect(tours_for(Catalyst::Testing.create_role)).to be_empty
  end

  it "is offered to Catalyst AI" do
    expect(Catalyst::BotAgent.tools).to include(described_class)
  end
end

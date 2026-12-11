require "rails_helper"

RSpec.describe Catalyst::HotwireNative::FontAwesomeIcon do
  def image_name(css_classes) = described_class.parse(css_classes)&.image_name

  it "names the image after the icon's style and name" do
    expect(image_name("fa-regular fa-paper-plane")).to eq("fa_regular_paper_plane")
    expect(image_name("fa-brands fa-github")).to eq("fa_brands_github")
  end

  it "takes the short and legacy prefixes, defaulting to solid" do
    expect(image_name("fa fa-th-large")).to eq("fa_solid_th_large")
    expect(image_name("far fa-clock")).to eq("fa_regular_clock")
    expect(image_name("fa-house")).to eq("fa_solid_house")
  end

  it "skips sizing, animation and family classes" do
    expect(image_name("fa-sharp fa-light fa-fw fa-2x fa-spin fa-rotate-90 fa-calendar-days")).to eq("fa_light_calendar_days")
  end

  it "has no image without an icon name" do
    expect(image_name("fa-solid")).to be_nil
    expect(image_name(nil)).to be_nil
  end
end

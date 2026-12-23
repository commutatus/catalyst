require "rails_helper"

RSpec.describe Catalyst::Static::IndexRedirect do
  let(:user) { FactoryBot.create(:user) }

  it "uses the user's default redirect path when present" do
    allow(user.ct_role).to receive(:default_redirect_path).and_return("/catalyst/custom")

    expect(described_class.call(current_user: user)).to eq("/catalyst/custom")
  end

  it "falls back to the users path for signed-in users" do
    expect(described_class.call(current_user: user)).to eq("#{Catalyst::Engine.mount_path}/users")
  end

  context "when the user model isn't registered in Catalyst" do
    before do
      allow(Catalyst::Model).to receive(:find_by).and_call_original
      allow(Catalyst::Model).to receive(:find_by).with(name: "User").and_return(nil)
      user.ct_role.update!(default_redirect_path: nil)
    end

    after { Catalyst::Current.reset }

    it "falls back to the first sidebar model the role can open" do
      model = Catalyst.config.catalyst_models.reject { |candidate| candidate.name == "User" }
        .find { |candidate| candidate.visible_on_sidebar && candidate.find_action("index") }
      user.ct_role.ct_permissions.destroy_all
      user.ct_role.ct_permissions.create!(ar_model_name: model.name, action_name: "index")

      expect(described_class.call(current_user: user)).to eq("#{Catalyst::Engine.mount_path}/#{model.route_key}")
    end

    it "falls back to the users path when the role can't open any model" do
      user.ct_role.ct_permissions.destroy_all

      expect(described_class.call(current_user: user)).to eq("#{Catalyst::Engine.mount_path}/users")
    end
  end

  it "falls back to sign in for guests" do
    expect(described_class.call(current_user: nil)).to eq("/users/sign_in")
  end
end

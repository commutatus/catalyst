require "rails_helper"

RSpec.describe Catalyst::Static::IndexRedirect do
  let(:user) { FactoryBot.create(:user) }

  it "uses the user's default redirect path when present" do
    allow(user.ct_role).to receive(:default_redirect_path).and_return("/cm_admin/custom")

    expect(described_class.call(current_user: user)).to eq("/cm_admin/custom")
  end

  it "falls back to the users path for signed-in users" do
    expect(described_class.call(current_user: user)).to eq("#{Catalyst::Engine.mount_path}/users")
  end

  it "falls back to sign in for guests" do
    expect(described_class.call(current_user: nil)).to eq("/users/sign_in")
  end
end

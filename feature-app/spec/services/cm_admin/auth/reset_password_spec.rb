require "rails_helper"

RSpec.describe Catalyst::Auth::ResetPassword do
  let(:user) do
    FactoryBot.create(:user, password: "OldPass1!", password_confirmation: "OldPass1!")
  end

  def call(password:, password_confirmation:)
    described_class.call(user:, password:, password_confirmation:)
  end

  it "requires both password fields" do
    result = call(password: "", password_confirmation: "")

    expect(result[:success]).to be false
    expect(result[:errors]).to eq(["Password and Confirm Password are required"])
  end

  it "updates the password and clears the reset token" do
    user.update_columns(reset_password_token: "token")

    result = call(password: "NewPass1!", password_confirmation: "NewPass1!")

    expect(result[:success]).to be true
    expect(user.reload.valid_password?("NewPass1!")).to be true
    expect(user.reset_password_token).to be_nil
  end

  it "returns validation errors for weak passwords" do
    result = call(password: "weak", password_confirmation: "weak")

    expect(result[:success]).to be false
    expect(result[:errors].join(" ")).to include("uppercase")
    expect(user.reload.valid_password?("weak")).to be false
  end
end

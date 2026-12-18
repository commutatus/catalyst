require "rails_helper"

RSpec.describe Catalyst::Auth::ChangePassword do
  let(:user) do
    FactoryBot.create(:user, password: "ValidPass1!", password_confirmation: "ValidPass1!")
  end

  def call(current_password:, password:, password_confirmation:)
    described_class.call(user:, current_password:, password:, password_confirmation:)
  end

  it "rejects an incorrect current password" do
    result = call(current_password: "wrong", password: "NewPass1!", password_confirmation: "NewPass1!")

    expect(result[:success]).to be false
    expect(result[:message]).to eq("The current password you entered is incorrect. Please try again.")
    expect(user.reload.valid_password?("NewPass1!")).to be false
  end

  it "updates the password with a valid current password" do
    result = call(current_password: "ValidPass1!", password: "NewPass1!", password_confirmation: "NewPass1!")

    expect(result[:success]).to be true
    expect(result[:message]).to eq("Password updated successfully.")
    expect(user.reload.valid_password?("NewPass1!")).to be true
  end

  it "returns validation errors for weak passwords" do
    result = call(current_password: "ValidPass1!", password: "weak", password_confirmation: "weak")

    expect(result[:success]).to be false
    expect(result[:message]).to include("uppercase")
  end

  it "escapes the errors and separates them with line breaks" do
    allow(user).to receive(:update).and_return(false)
    user.errors.add(:base, "<b>First</b>")
    user.errors.add(:base, "Second")

    result = call(current_password: "ValidPass1!", password: "weak", password_confirmation: "weak")

    expect(result[:message]).to eq("&lt;b&gt;First&lt;/b&gt;<br>Second")
  end
end

require "rails_helper"

RSpec.describe CmAdmin::RequestCache do
  let(:user) { FactoryBot.build_stubbed(:user) }

  before do
    allow(::Current).to receive(:user).and_return(user)
    described_class.clear
  end

  describe ".fetch" do
    it "runs the block once per bucket and key" do
      calls = 0

      2.times { described_class.fetch(:policy_checks, %w[DemoForm index]) { calls += 1 } }

      expect(calls).to eq(1)
    end

    it "remembers false and nil answers instead of recomputing them" do
      calls = 0

      2.times { described_class.fetch(:record_in_scope, [1]) { (calls += 1) && false } }
      2.times { described_class.fetch(:record_in_scope, [2]) { (calls += 1) && nil } }

      expect(calls).to eq(2)
      expect(described_class.fetch(:record_in_scope, [1]) { true }).to be false
    end

    it "keeps buckets apart when keys match" do
      described_class.fetch(:policy_checks, :same) { :check }

      expect(described_class.fetch(:policy_scopes, :same) { :scope }).to eq(:scope)
    end

    it "keeps answers apart per user so a mid-request user switch cannot reuse them" do
      described_class.fetch(:policy_checks, :key) { :first_user }
      allow(::Current).to receive(:user).and_return(FactoryBot.build_stubbed(:user))

      expect(described_class.fetch(:policy_checks, :key) { :second_user }).to eq(:second_user)
    end

    it "raises on an unknown bucket so a typo cannot create a silent cache" do
      expect { described_class.fetch(:policy_check, :key) { true } }.to raise_error(ArgumentError, /unknown/)
    end
  end

  describe ".clear" do
    it "drops every bucket" do
      described_class.fetch(:policy_checks, :key) { :stale }

      described_class.clear

      expect(described_class.fetch(:policy_checks, :key) { :fresh }).to eq(:fresh)
    end
  end

  it "does not outlive the request" do
    described_class.fetch(:policy_checks, :key) { :stale }

    ::CmCurrent.reset

    expect(::CmCurrent.request_cache).to be_nil
  end
end

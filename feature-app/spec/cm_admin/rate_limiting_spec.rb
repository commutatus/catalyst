require "rails_helper"

RSpec.describe "Rate limiting" do
  let(:memory_store) { ActiveSupport::Cache::MemoryStore.new }

  # rate_limit captures its store when the class is defined, so the
  # MemoryStore must be in place before the anonymous class is created.
  let(:rate_limited_controller_class) do
    original_store = ActionController::Base.cache_store
    begin
      ActionController::Base.cache_store = memory_store
      Class.new(ActionController::Base) do
        rate_limit to: 2, within: 1.minute, with: -> { head :too_many_requests }

        def index = head :ok
      end
    ensure
      ActionController::Base.cache_store = original_store
    end
  end

  def dispatch_index(env = {})
    rate_limited_controller_class.action(:index).call(Rack::MockRequest.env_for("/", env))
  end

  it "returns 429 once the limit is exceeded" do
    2.times { expect(dispatch_index[0]).to eq(200) }

    expect(dispatch_index[0]).to eq(429)
  end

  it "tracks limits independently per IP" do
    ip_a = {"REMOTE_ADDR" => "203.0.113.10"}
    ip_b = {"REMOTE_ADDR" => "203.0.113.20"}

    2.times { expect(dispatch_index(ip_a)[0]).to eq(200) }
    expect(dispatch_index(ip_b)[0]).to eq(200)
    expect(dispatch_index(ip_a)[0]).to eq(429)
  end
end

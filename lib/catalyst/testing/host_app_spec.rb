# Run by bin/rails catalyst:test in apps that have no spec of their own for these checks.
require "rails_helper"
require "catalyst/testing/rspec"

RSpec.describe "Catalyst", type: :request do
  it_behaves_like "a catalyst host app"
end

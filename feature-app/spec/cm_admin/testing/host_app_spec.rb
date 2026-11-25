require "rails_helper"

RSpec.describe "cm-admin host app checks", type: :request do
  it_behaves_like "valid catalyst model definitions"
  it_behaves_like "catalyst pages render"
end

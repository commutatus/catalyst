require "rails_helper"

RSpec.describe "Catalyst host app checks", type: :request do
  it_behaves_like "valid catalyst model definitions"
  it_behaves_like "catalyst pages render"
  it_behaves_like "catalyst option search"
  it_behaves_like "catalyst actions run"
end

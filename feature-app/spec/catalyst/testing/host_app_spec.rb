require "rails_helper"

RSpec.describe "Catalyst host app checks", type: :request do
  it_behaves_like "valid catalyst model definitions"
  it_behaves_like "catalyst pages render"
  it_behaves_like "catalyst option search"
  # export_all returns a relation, which is what action_notifications_spec uses to test a crashing action.
  it_behaves_like "catalyst actions run", skip: ["DemoForm#export_all"]
end

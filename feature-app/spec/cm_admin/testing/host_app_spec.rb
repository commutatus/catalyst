require "rails_helper"

RSpec.describe "cm-admin host app checks", type: :request do
  it_behaves_like "valid cm_admin model definitions"
  it_behaves_like "cm_admin pages render"
end

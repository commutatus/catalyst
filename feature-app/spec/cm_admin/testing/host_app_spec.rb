require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "cm-admin host app checks", type: :request do
  it_behaves_like "a valid cm_admin configuration"
  it_behaves_like "cm_admin pages render"
end

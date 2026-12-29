require "test_helper"

# Copied into an app made from docs-site/static/template.rb by the "App template" workflow.
class AdminTest < ActionDispatch::IntegrationTest
  test "the seeded admin signs in and sees the Users page" do
    Rails.application.load_seed
    get "/catalyst"
    assert_redirected_to "/users/sign_in"

    post "/validate_email", params: {identifier: "admin@example.com", email: "admin@example.com"}
    follow_redirect!
    assert_select "input[type=password]"

    post "/validate_credentials", params: {identifier: "admin@example.com", password: "password"}
    get "/catalyst/users"
    assert_response :success
    assert_includes response.body, "admin@example.com"
  end
end

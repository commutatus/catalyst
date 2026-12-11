module Catalyst
  class TutorialsController < ApplicationController
    CATEGORY_ORDER = ["The basics", "Features"].freeze

    # The catalyst layout links to the host app's routes (root_path, sign out), as the model pages do.
    helper Rails.application.routes.url_helpers

    before_action { Catalyst::Authorization.load_permissions }

    def index
      @page_title = "Tutorials"
      completed = OnboardingProgress.where(owner: current_user).where.not(completed_at: nil).pluck(:key)
      @tutorials = helpers.tutorial_onboardings
        .map { |definition| {definition:, completed: completed.include?(definition.key)} }
        .group_by { |tutorial| tutorial[:definition].category }
        .sort_by { |category, _| [CATEGORY_ORDER.index(category) || CATEGORY_ORDER.size, category] }
    end
  end
end

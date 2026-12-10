module Catalyst
  class OnboardingsController < ApplicationController
    before_action :require_onboarding

    def announce = record(:mark_announced!)

    def dismiss = record(:mark_dismissed!)

    def complete = record(:mark_completed!)

    private

    def record(event)
      OnboardingProgress.create_or_find_by!(owner: current_user, key: params[:key]).public_send(event)
      head :no_content
    end

    def require_onboarding
      return head :not_found unless Catalyst::Onboarding.find(params[:key])

      head :unauthorized unless current_user
    end
  end
end

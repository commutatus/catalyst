# Base controller for ViewComponent previews (Lookbook + render_preview).
# Mixes in the cm_admin helpers so components render with production formatting
# (show_field_value badges/links, ct_path, pagy helpers) instead of fallbacks.
class ComponentPreviewController < ApplicationController
  include ViewComponent::PreviewActions

  helper Catalyst::ViewHelpers
  helper Catalyst::ApplicationHelper
  helper LocalTimeHelper
end

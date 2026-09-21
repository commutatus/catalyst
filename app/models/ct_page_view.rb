class CtPageView < ApplicationRecord
  has_paper_trail

  belongs_to :owner, polymorphic: true

  scope :search_filter, lambda { |query|
    return all if query.blank?

    where("name LIKE ?", "%#{query}%")
  }

  def apply_params
    query = { ct_page_view: id }
    query[:filters] = CmAdmin::Utils.encode_filter_params(filter_params) if filter_params.present?
    query[:sort] = sort_params if sort_params.present?
    query
  end

  def to_query
    Rack::Utils.build_nested_query(apply_params)
  end

  def apply_url(current_url = nil)
    base_path = CmAdmin::Engine.routes.url_helpers.send("cm_index_#{ar_model_name.underscore}_path")
    return "#{base_path}?#{to_query}" if associated_ar_model_name.blank? || current_url.blank?

    uri = URI.parse(current_url)
    query = Rack::Utils.parse_nested_query(uri.query.to_s)
                       .except('ct_page_view', 'filters', 'sort', 'page')
                       .merge(apply_params)
    "#{uri.path}?#{query.to_query}"
  rescue URI::InvalidURIError
    "#{base_path}?#{to_query}"
  end

  def cleared_url(current_url = nil)
    base_path = CmAdmin::Engine.routes.url_helpers.send("cm_index_#{ar_model_name.underscore}_path")
    return base_path if associated_ar_model_name.blank? || current_url.blank?

    uri = URI.parse(current_url)
    query = Rack::Utils.parse_nested_query(uri.query.to_s).except('ct_page_view')
    uri.path + (query.present? ? "?#{query.to_query}" : '')
  rescue URI::InvalidURIError
    base_path
  end
end

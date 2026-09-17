class CtPageView < ApplicationRecord
  has_paper_trail

  belongs_to :owner, polymorphic: true

  scope :search_filter, lambda { |query|
    return all if query.blank?

    where("name LIKE ?", "%#{query}%")
  }

  def to_query
    query = { ct_page_view: id }
    query[:filters] = CmAdmin::Utils.encode_filter_params(filter_params) if filter_params.present?
    query[:sort] = sort_params if sort_params.present?
    Rack::Utils.build_nested_query(query)
  end

  def apply_url
    base_path = CmAdmin::Engine.routes.url_helpers.send("cm_index_#{ar_model_name.underscore}_path")
    "#{base_path}?#{to_query}"
  end
end

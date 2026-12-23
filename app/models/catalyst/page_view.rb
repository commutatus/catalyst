class Catalyst::PageView < ApplicationRecord
  self.table_name = "ct_page_views"
  attribute :ar_model_name, Catalyst::Upgrade::LegacyNames::Type.new
  attribute :associated_ar_model_name, Catalyst::Upgrade::LegacyNames::Type.new

  has_paper_trail

  CLEARED_PARAM = "clear_ct_page_view".freeze
  VIEW_QUERY_KEYS = ["current_ct_page_view_id", "filters", "sort", "page", "view_type", "per_page", CLEARED_PARAM].freeze
  VIEW_STATE_DEFAULTS = {
    filter_params: {},
    sort_params: {},
    visible_columns: [],
    hidden_columns: [],
    records_per_page: Catalyst.default_per_page,
    view_type: "table"
  }.freeze

  belongs_to :owner, polymorphic: true

  enum :view_type, {table: 0, card: 1, kanban: 2, calendar: 3}, prefix: true

  before_save :unset_other_defaults, if: -> { is_default? && will_save_change_to_is_default? }

  scope :search_filter, lambda { |query|
    return all if query.blank?

    where("name LIKE ?", "%#{query}%")
  }

  def apply_params
    query = {current_ct_page_view_id: id}
    query[:filters] = Catalyst::Utils.encode_filter_params(filter_params) if filter_params.present?
    query[:sort] = sort_params if sort_params.present?
    query[:view_type] = view_type unless view_type_table?
    query
  end

  def to_query
    Rack::Utils.build_nested_query(apply_params)
  end

  def apply_url(current_url = nil)
    base_path = index_base_path
    return "#{base_path}?#{to_query}" if associated_ar_model_name.blank? || current_url.blank?

    uri = URI.parse(current_url)
    query = Rack::Utils.parse_nested_query(uri.query.to_s)
      .except(*VIEW_QUERY_KEYS)
      .merge(apply_params)
    "#{uri.path}?#{query.to_query}"
  rescue URI::InvalidURIError
    "#{base_path}?#{to_query}"
  end

  def cleared_url(current_url = nil)
    base_path = index_base_path
    cleared_query = {CLEARED_PARAM => "true"}
    return "#{base_path}?#{cleared_query.to_query}" if associated_ar_model_name.blank? || current_url.blank?

    uri = URI.parse(current_url)
    query = Rack::Utils.parse_nested_query(uri.query.to_s).except("current_ct_page_view_id").merge(cleared_query)
    "#{uri.path}?#{query.to_query}"
  rescue URI::InvalidURIError
    "#{base_path}?#{cleared_query.to_query}"
  end

  private

  def index_base_path
    helpers = Catalyst::Engine.routes.url_helpers
    helper_name = "ct_index_#{Catalyst::Model.singular_route_key_for(ar_model_name)}_path"
    helpers.respond_to?(helper_name) ? helpers.send(helper_name) : "/"
  end

  def unset_other_defaults
    self.class.where(owner: owner, ar_model_name: ar_model_name, associated_ar_model_name: associated_ar_model_name, is_default: true)
      .where.not(id: id)
      .update_all(is_default: false)
  end
end

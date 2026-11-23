# frozen_string_literal: true

# Single source of truth for DSL value whitelists.
#
# Kept dependency-free (plain frozen literals, no requires) so both the engine's
# boot-time validators and the RuboCop DSL cops (lib/rubocop/cop/cm_admin/) can
# reference the same lists without loading ActiveSupport.
module CmAdmin
  module DslConstants # rubocop:disable Metrics/ModuleLength
    # `field_type:` values for `column` and `field`.
    FIELD_TYPES = %i[
      association
      attachment
      badge
      boolean
      color_picker
      custom
      date
      datetime
      decimal
      drawer
      enum
      image
      integer
      link
      link_to_phone
      link_to_email
      money
      money_with_symbol
      rich_text
      string
      text
    ].freeze

    BADGE_COLORS = %w[blue yellow orange purple cyan green gray red].freeze
    BADGE_CLASSES = BADGE_COLORS.map { |color| "cm-badge-#{color}" }.freeze

    # `input_type:` values for `form_field`.
    INPUT_TYPES = %i[
      integer decimal string single_select multi_select date date_time text phone switch custom_single_select
      checkbox_group single_file_upload multi_file_upload hidden rich_text check_box radio_button custom_string
      custom_date radio_button_group color_picker email
    ].freeze

    # `filter` filter types — `:search` is the only one that accepts an array of columns.
    FILTER_TYPES = %i[date multi_select range search single_select string].freeze

    # Action-level whitelists (custom_action / bulk_action / dashboards / tabs).
    DISPLAY_TYPES = %i[button modal form_modal page form_page route icon_only link].freeze
    ACTION_TYPES = %i[default custom tab bulk_action dashboard tab_scoped].freeze
    ROUTE_TYPES = %i[collection member].freeze
    VERBS = %i[get post put patch delete].freeze
    ALERT_TYPES = %i[flash banner].freeze
    EXECUTION_MODES = %i[bulk individual].freeze
    RELATIONSHIP_TYPES = %i[has_many has_one].freeze
    INDEX_VIEW_TYPES = %i[table card kanban].freeze
    SORT_DIRECTIONS = %w[asc desc].freeze
    SORT_DATATYPES = %w[STRING INTEGER NUMERIC DATE TIMESTAMP].freeze

    # Options-hash keys each DSL method forwards to its model via
    # `attributes.each { |k, v| send("#{k}=", v) }` — the model's
    # attr_accessor list plus keys consumed before the loop (`ar_model`
    # is `attributes.delete`d, never sent). An unknown key is a
    # NoMethodError at boot; feature-app specs assert these lists stay
    # in sync with the real attr_accessors.
    OPTION_KEYS = {
      field: %i[
        field_name label label_method header field_type format precision width helper_method preview link_text prefix
        suffix badge_class height display_if association_name association_type col_size header_html_attrs
        display_as_local_time copyable copy_format timezone badge_helper_texts ar_model
      ].freeze,
      column: %i[
        field_name field_type header format prefix suffix exportable round height width cm_css_class link url custom_method
        helper_method managable lockable drawer_partial badge_class display_if association_name association_type
        viewable link_text export_method add_to_filter card_image card_footer card_title no_wrap
        display_as_local_time field_identifier copyable copy_format timezone precision badge_helper_texts ar_model
      ].freeze,
      form_field: %i[
        field_name label header input_type collection disabled helper_method placeholder display_if html_attrs target
        col_size options_url helper_text image_preview can_create_new_entity header_html_attrs is_required
        default_value timezone label_link ar_model
      ].freeze,
      nested_form_field: %i[
        field_name display_type fields associated_fields parent_field header label submit_text is_deletable is_creatable
        is_positionable show_serial_numbers is_clonable display_if allowed_grid_fields grid_column_count
        default_view_type enable_floating_label html_attrs
      ].freeze,
      filter: %i[
        db_column_name filter_type placeholder collection filter_with helper_method display_name
        active_by_default allow_empty_option display_if default_value allow_select_all_option
      ].freeze,
      alert: %i[header body type icon_name partial display_if html_attrs partial_locals].freeze,
      alert_box: %i[header body type icon_name partial display_if html_attrs partial_locals].freeze,
      chart: %i[
        field_name title description chart_type display_if col_size html_attrs options x_label y_label legends chart_attrs
        unit decimals colors date_format highlight animation data_block
      ].freeze,
      metric_card: %i[field_name title description display_if col_size html_attrs partial align data_block].freeze,
      table: %i[
        source_method table_id eager_load_associations per_page columns associated_model_name display_if parent_action_name sort_columns
        default_scopes title description ar_model
      ].freeze,
      all_db_columns: %i[exclude].freeze
    }.freeze

    # Models that skip `send("#{key}=", value)` when the value is nil —
    # an unknown key with a nil value is silently ignored there, not a
    # crash. Every other option model sends unconditionally.
    NIL_GUARDED_OPTION_METHODS = %i[field column form_field].freeze

    # Declared keyword parameters per DSL method — an unknown key is an
    # ArgumentError at boot (Ruby kwarg check, not the `send` loop).
    KWARG_KEYS = {
      actions: %i[only except],
      mcp_actions: %i[only except],
      cm_index: %i[display_name page_title page_description partial view_type],
      cm_dashboard: %i[display_name icon_name page_title page_description partial show_on_index],
      cm_show: %i[display_name page_title page_description partial],
      cm_edit: %i[display_name page_title page_description partial redirect_to display_if],
      cm_new: %i[display_name page_title page_description partial redirect_to allow_create_action],
      cm_destroy: %i[display_name page_title page_description confirmation_text partial display_if],
      cm_section: %i[display_if col_size html_attrs partial dynamic_fields],
      cm_show_section: %i[display_if col_size html_attrs partial],
      nested_form_section: %i[display_if col_size html_attrs partial],
      row: %i[display_if html_attrs],
      title_icon: %i[icon_name url tooltip display_if],
      kanban_view: %i[exclude only],
      action_group: %i[icon_name icon_style],
      tab: %i[
        associated_model layout_type layout partial display_if show_count view_type
        associated_model_name allow_create_action eager_load_associations relationship_type
      ],
      custom_action: %i[
        name page_title page_description display_name verb layout layout_type partial path
        display_type redirect_to modal_configuration url_params display_if route_type icon_name
        icon_style group_name success_message error_message alert_type show_on_index
      ],
      bulk_action: %i[
        name display_name display_if redirection_url icon_name verb display_type
        modal_configuration route_type partial icon_style execution_mode success_message
        error_message alert_type
      ],
      sort: %i[column display_name default default_direction datatype sort_with display_if],
      importable: %i[
        class_name importer_type sample_file_path route_type display_if page_configuration
        page_title page_description display_name
      ]
    }.freeze

    # Options methods that silently ignore unknown keys instead of
    # crashing (`Table` guards with respond_to?, `all_db_columns` reads
    # only :exclude) — an unknown key is dead config, a warning.
    SILENT_IGNORE_OPTION_METHODS = %i[table all_db_columns].freeze

    # Positional-argument bounds per DSL method — calling outside the
    # range raises ArgumentError at boot. A trailing non-braced hash is
    # keyword/options sugar, not positional.
    POSITIONAL_ARITY = {
      cm_index: (0..0),
      cm_show: (0..0),
      cm_new: (0..0),
      cm_edit: (0..0),
      cm_destroy: (0..0),
      title_icon: (0..0),
      row: (0..0),
      form: (0..0),
      on_submit: (0..0),
      actions: (0..0),
      mcp_actions: (0..0),
      importable: (0..0),
      cm_dashboard: (1..1),
      cm_section: (1..1),
      cm_show_section: (1..1),
      nested_form_section: (1..1),
      step: (1..1),
      tab: (2..2),
      kanban_view: (1..1),
      action_group: (1..1),
      page_title: (1..1),
      page_description: (1..1),
      column: (1..2),
      field: (1..2),
      form_field: (1..3),
      nested_form_field: (1..2),
      filter: (1..3),
      chart: (1..2),
      metric_card: (1..2),
      table: (1..2),
      alert: (0..1),
      alert_box: (0..1),
      all_db_columns: (0..1),
      scope_list: (0..1),
      eager_load_associations: (0..1),
      comments_tab: (0..1),
      paginate: (1..1),
      icon_name: (0..1),
      display_name: (0..1),
      visible_on_sidebar: (0..1),
      policy_scopes: (0..1),
      default_scopes: (0..1),
      additional_permitted_fields: (0..1),
      override_policy: (0..1),
      global_search_fields: (0..1),
      mcp_enabled: (0..1),
      description: (0..1)
    }.freeze

    # Keyword parameters that must be present — missing raises ArgumentError.
    REQUIRED_KWARGS = {
      importable: %i[class_name importer_type]
    }.freeze

    # Keys whose literal values are whitelisted by the runtime — anything
    # else raises ArgumentError/NoMethodError at boot. allow_nil reflects
    # whether the runtime treats nil as unset (show_on_index) or crashes
    # on it (importer_type calls nil.to_sym).
    VALUE_ENUMS = {
      cm_dashboard: {
        show_on_index: {
          values: [true, false],
          allow_nil: true
        }
      },
      importable: {
        importer_type: {
          values: %i[default_importer custom_importer],
          allow_nil: false
        }
      }
    }.freeze

    # Methods whose signatures neither accept `&` nor call `yield` — a
    # block passed to them is silently dropped.
    DEAD_BLOCK_METHODS = %i[
      field form_field column filter alert alert_box sort page_title
      page_description kanban_view scope_list eager_load_associations
      comments_tab paginate all_db_columns cm_destroy
    ].freeze
  end
end

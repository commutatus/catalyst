# frozen_string_literal: true

module Catalyst
  # Single source of truth for DSL whitelists. Runtime model classes alias these
  # constants and the Catalyst RuboCop cops read them, so the linter can never
  # drift from what the engine accepts at boot.
  module DslConstants # rubocop:disable Metrics/ModuleLength
    FIELD_TYPES = %i[
      association attachment badge boolean color_picker custom date datetime decimal drawer enum image integer
      link link_to_phone link_to_email money money_with_symbol rich_text string text
    ].freeze

    BADGE_COLORS = %w[blue yellow orange purple cyan green gray red].freeze
    BADGE_CLASSES = BADGE_COLORS.map { |color| "ct-badge-#{color}" }.freeze

    INPUT_TYPES = %i[
      integer decimal string single_select multi_select date datetime text phone switch custom_single_select
      checkbox_group single_file_upload multi_file_upload hidden rich_text check_box radio_button custom_string
      custom_date radio_button_group color_picker email
    ].freeze

    FILTER_TYPES = Set[:date, :multi_select, :range, :search, :single_select, :string].freeze

    DEPRECATED_FILTER_OPTIONS = {collection: :helper_method}.freeze

    DISPLAY_TYPES = %i[button modal form_modal page form_page route icon_only link].freeze
    DEPRECATED_DISPLAY_TYPES = Set[:icon_only].freeze
    ACTION_TYPES = %i[default custom tab bulk_action dashboard tab_scoped].freeze
    ROUTE_TYPES = %i[collection member].freeze
    IMPORTER_TYPES = %i[default_importer custom_importer].freeze
    RELATIONSHIP_TYPES = %i[has_many has_one].freeze

    SORT_DIRECTIONS = %w[asc desc].freeze
    SORT_DATATYPES = %w[STRING INTEGER NUMERIC DATE TIMESTAMP].freeze
    DEFAULT_SORT_DIRECTION = "desc"

    HTTP_VERBS = %i[get post put patch delete options head].freeze
    EXECUTION_MODES = %i[bulk individual].freeze
    ALERT_TYPES = %i[flash banner].freeze
    LAYOUT_TYPES = %w[ct_association_index ct_association_show].freeze
    VIEW_TYPES = %i[table card kanban calendar].freeze
    NESTED_DISPLAY_TYPES = %i[table card table_with_grid].freeze
    NESTED_VIEW_TYPES = %i[table grid].freeze
    ALERT_BOX_TYPES = %i[info success danger warning].freeze
    SEARCH_FILTER_COLUMNS = %i[formatted_id id email name].freeze
    MCP_ALL_ACTIONS = %i[list get aggregate create update].freeze

    TITLE_CASE_ACRONYMS = %w[ID URL API OTP PDF CSV SMS GST PAN UPI SKU FAQ SEO HTML JSON iOS].freeze
    TITLE_CASE_MINOR_WORDS = %w[a an and as at but by for in nor of on or per the to via vs].freeze
    TITLE_CASE_LOWERCASE_WORDS = %w[sq ft kg g km m cm mm ml l hr hrs min mins sec secs].freeze

    DEFAULT_ACTION_NAMES = %i[
      index new show create edit update destroy history custom_action export mentions rich_text_templates
    ].freeze

    # cm_-prefixed DSL names removed in the Catalyst rename — calling them raises
    # NoMethodError at boot.
    REMOVED_DSL_NAMES = {
      cm_admin: :catalyst,
      cm_index: :index,
      cm_show: :show,
      cm_new: :new,
      cm_edit: :edit,
      cm_destroy: :destroy,
      cm_dashboard: :dashboard,
      cm_section: :section,
      cm_show_section: :show_section
    }.freeze

    DEPRECATED_DSL_NAMES = {
      show_section: :section
    }.freeze

    # Option keys each DSL method forwards via `send("#{key}=")`. Unknown keys
    # raise NoMethodError at boot for every receiver except `table`, which
    # silently tolerates them.
    OPTION_KEYS = { # rubocop:disable Lint/UselessConstantScoping
      column: %i[
        field_name field_type header format prefix suffix exportable round height width ct_css_class link url
        custom_method helper_method managable lockable drawer_partial badge_class display_if association_name
        association_type viewable link_text export_method add_to_filter card_image card_footer card_title no_wrap
        display_as_local_time field_identifier copyable copy_format timezone precision badge_helper_texts ar_model
      ],
      field: %i[
        field_name label label_method header field_type format precision width helper_method preview link_text
        prefix suffix badge_class height display_if association_name association_type col_size header_html_attrs
        display_as_local_time copyable copy_format timezone badge_helper_texts ar_model
      ],
      form_field: %i[
        field_name label header input_type collection disabled helper_method placeholder display_if html_attrs
        col_size helper_text image_preview can_create_new_entity header_html_attrs is_required default_value
        timezone label_link fetch_config ar_model
      ],
      nested_form_field: %i[
        field_name display_type fields associated_fields parent_field header label submit_text is_deletable
        is_creatable is_positionable show_serial_numbers is_clonable display_if allowed_grid_fields
        grid_column_count default_view_type enable_floating_label html_attrs
      ],
      filter: %i[
        db_column_name filter_type placeholder filter_with helper_method display_name active_by_default
        allow_empty_option display_if default_value allow_select_all_option fetch_config
      ],
      alert: %i[header body type icon_name partial partial_locals display_if html_attrs],
      # Section#alert_box takes a positional options hash through Alert's
      # send-loop (same attr surface as the Model kwargs version).
      alert_box: %i[header body type icon_name partial partial_locals display_if html_attrs],
      chart: %i[
        field_name data_block title description chart_type display_if col_size html_attrs options x_label y_label
        legends chart_attrs unit decimals colors date_format highlight animation
      ],
      metric_card: %i[field_name data_block title description display_if col_size html_attrs partial align],
      table: %i[
        table_id eager_load_associations per_page associated_model_name display_if sort_columns default_scopes
        title description ar_model source_method columns parent_action_name
      ]
    }.freeze

    # Methods that silently tolerate unknown option keys (Table#initialize uses
    # `respond_to?` guards). Unknown keys here are warnings, not errors.
    SILENT_IGNORE_OPTION_METHODS = Set[:table].freeze

    # Positional option-hash/array arguments that crash on a literal of the
    # wrong shape — `chart :x, "y"` → `"y".each` → NoMethodError; the entry is
    # `method => [argument_index, :hash|:array]`.
    ARG_SHAPES = {
      column: [1, :hash],
      field: [1, :hash],
      form_field: [1, :hash],
      nested_form_field: [1, :hash],
      chart: [1, :hash],
      metric_card: [1, :hash],
      table: [1, :hash],
      alert: [0, :hash],
      alert_box: [0, :hash],
      all_db_columns: [0, :hash],
      comments_tab: [0, :hash],
      policy_scopes: [0, :array]
    }.freeze

    # Options that must be callables — a literal non-callable raises
    # NoMethodError when the engine `.call`s it at request time. Arity is the
    # argument count the engine passes (or a Range); only literal lambdas
    # (`->`, `lambda`) are checked — `proc`/`Proc.new` tolerate any arity.
    # Arity differs per receiver: form-render paths dispatch through
    # `call_display_if`/`visible?` (1-2 args), custom actions call
    # `error_message` with (record, errors) but bulk actions with (records).
    CALLABLE_OPTIONS = {
      column: {display_if: 1},
      field: {display_if: 1},
      filter: {display_if: 1, default_value: 0},
      sort: {display_if: 1},
      form_field: {display_if: (1..2), disabled: 1},
      nested_form_field: {
        display_if: (1..2), is_creatable: 1, is_deletable: 1, is_positionable: 1,
        is_clonable: 1, show_serial_numbers: 1
      },
      section: {display_if: (1..2)},
      show_section: {display_if: (1..2)},
      nested_form_section: {display_if: (1..2)},
      row: {display_if: (1..2)},
      alert_box: {display_if: (1..2)},
      alert: {display_if: 1},
      tab: {display_if: 1, allow_create_action: 0},
      index: {allow_create_action: 0},
      new: {allow_create_action: 0, redirect_to: 1, display_if: 1},
      edit: {redirect_to: 1, display_if: 1},
      destroy: {display_if: 1},
      title_icon: {display_if: 1},
      chart: {display_if: 1},
      metric_card: {display_if: 1},
      table: {display_if: 1},
      importable: {display_if: 1},
      custom_action: {display_if: 1, redirect_to: 1, success_message: 1, error_message: 2},
      bulk_action: {display_if: 1, redirect_to: 1, success_message: 1, error_message: 1}
    }.freeze

    # Options that accept literals OR callables — `resolve_field_attribute`
    # returns non-callable values as-is but `.call`s a Proc with the record.
    # Only lambda arity is checked; any other literal is legal.
    CALLABLE_OR_LITERAL = {
      form_field: {default_value: 1}
    }.freeze

    # Positional argument arity: method => allowed count range.
    POSITIONAL_ARITY = {
      index: (0..0),
      show: (0..0),
      new: (0..0),
      edit: (0..0),
      destroy: (0..0),
      dashboard: (1..1),
      tab: (2..2),
      kanban_view: (1..1),
      calendar_view: (0..0),
      page_title: (1..1),
      page_description: (1..1),
      section: (1..1),
      show_section: (1..1),
      nested_form_section: (1..1),
      step: (1..1),
      column: (1..2),
      field: (1..2),
      form_field: (1..3),
      nested_form_field: (1..2),
      chart: (1..2),
      metric_card: (1..2),
      table: (1..2),
      filter: (1..3),
      alert: (0..1),
      alert_box: (0..1),
      action_group: (1..1),
      paginate: (1..1),
      scope_list: (0..1),
      eager_load_associations: (0..1),
      all_db_columns: (0..1),
      row: (0..0),
      title_icon: (0..0),
      actions: (0..0),
      mcp_actions: (0..0),
      importable: (0..0),
      form: (0..0),
      on_submit: (0..0),
      custom_action: (0..0),
      bulk_action: (0..0),
      sort: (0..0),
      comments_tab: (0..1),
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

    # Keyword-signature methods — an unknown key raises ArgumentError at boot
    # (Ruby's kwargs checking), so these are checked differently from the
    # send-loop OPTION_KEYS above.
    KWARG_KEYS = {
      index: %i[display_name page_title page_description partial view_type],
      dashboard: %i[display_name icon_name page_title page_description partial show_on_index],
      show: %i[display_name page_title page_description partial],
      edit: %i[display_name page_title page_description partial redirect_to display_if],
      new: %i[display_name page_title page_description partial redirect_to allow_create_action],
      destroy: %i[display_name page_title page_description confirmation_text partial display_if],
      title_icon: %i[icon_name url tooltip display_if],
      kanban_view: %i[exclude only],
      calendar_view: %i[date_field end_field color_by],
      tab: %i[
        associated_model layout_type layout partial display_if show_count view_type associated_model_name
        allow_create_action eager_load_associations relationship_type group_name
      ],
      row: %i[display_if html_attrs],
      section: %i[display_if col_size html_attrs partial dynamic_fields],
      show_section: %i[display_if col_size html_attrs partial],
      nested_form_section: %i[display_if col_size html_attrs partial],
      custom_action: %i[
        name page_title page_description display_name verb layout layout_type partial path display_type
        redirect_to modal_configuration url_params display_if route_type icon_name icon_style group_name
        success_message error_message alert_type show_on_index
      ],
      bulk_action: %i[
        name display_name display_if redirection_url icon_name verb display_type modal_configuration
        route_type partial icon_style execution_mode success_message error_message alert_type
      ],
      sort: %i[column display_name default default_direction datatype sort_with display_if],
      alert_box: %i[header body type icon_name partial partial_locals display_if html_attrs],
      importable: %i[
        class_name importer_type sample_file_path route_type display_if page_configuration page_title
        page_description display_name
      ],
      actions: %i[only except],
      mcp_actions: %i[only except],
      action_group: %i[icon_name icon_style],
      step: %i[],
      form: %i[],
      on_submit: %i[],
      paginate: %i[]
    }.freeze

    # Models that skip nil-valued option keys in their send loop — an unknown
    # key with `nil` is silently dropped (warning), a non-literal value may or
    # may not crash. Everywhere else unknown keys raise unconditionally.
    NIL_GUARDED_OPTION_METHODS = Set[:column, :field, :form_field].freeze

    # Literal option values validated against a whitelist at boot (:error) or
    # silently normalized/misrendered (:warning), grouped by DSL method.
    # Methods with dedicated cops (custom/bulk action options, filter types,
    # sort normalization, field_type, input_type, badge_class) are covered by
    # those cops instead.
    VALUE_ENUMS = {
      tab: {
        relationship_type: {values: RELATIONSHIP_TYPES, severity: :warning, allow_nil: true},
        layout_type: {values: LAYOUT_TYPES, severity: :warning, allow_nil: true},
        view_type: {values: VIEW_TYPES, severity: :warning, allow_nil: true}
      },
      index: {
        view_type: {values: VIEW_TYPES, severity: :warning, allow_nil: true}
      },
      dashboard: {
        show_on_index: {values: [true, false], severity: :error, allow_nil: true}
      },
      nested_form_field: {
        # `display_type` falls through the render case to the card view — it
        # misrenders rather than raising, so :warning. `default_view_type`
        # is validated and raises.
        display_type: {values: NESTED_DISPLAY_TYPES, severity: :warning, allow_nil: false},
        default_view_type: {values: NESTED_VIEW_TYPES, severity: :error, allow_nil: false}
      },
      alert_box: {
        type: {values: ALERT_BOX_TYPES, severity: :warning, allow_nil: true}
      },
      alert: {
        type: {values: ALERT_BOX_TYPES, severity: :warning, allow_nil: true}
      },
      importable: {
        importer_type: {values: IMPORTER_TYPES, severity: :error, allow_nil: false},
        # The import form posts `".../import"` unless `route_type == :member`
        # (form_helper) — a `"member"` String fails that comparison, so the
        # member route is drawn but the form posts to the collection path.
        route_type: {values: ROUTE_TYPES, severity: :error, allow_nil: true, strict_syms: %i[member]}
      },
      custom_action: {
        # Invalid values silently skip the layout case in Action#initialize.
        layout_type: {values: LAYOUT_TYPES, severity: :warning, allow_nil: true}
      }
    }.freeze

    # Keyword arguments that must be present — dsl_method forwards the kwarg
    # with a nil default, which overwrites `set_default_values` before
    # validation runs (`display_type.to_sym` → NoMethodError; a nil `verb`
    # crashes at `send(act.verb, …)` in routes). BulkAction forces `verb =
    # :post` after super, so only `display_type` is required there.
    REQUIRED_KWARGS = {
      importable: %i[class_name importer_type],
      custom_action: %i[name verb display_type],
      bulk_action: %i[name display_type],
      calendar_view: %i[date_field]
    }.freeze

    # Options whose setter accepts a literal `nil` (send-loops have no nil
    # guard, so `nil` overwrites the default) but whose consumer crashes on
    # it — a validation (`(1..12).exclude?(nil)`, `nil.to_sym`) or an
    # unconditional `value.call` the engine makes at render. Deliberately
    # absent: options re-guarded after the loop (`chart`/`metric_card`/`sort`
    # `||=`, `section`/`tab`/`importable` `||` defaults, `title_icon`
    # `.compact`, `allow_create_action` safe-navigation, `filter`'s
    # `default_value` `present?` gate) and keys the nil-guarded
    # column/field/form_field send-loops skip entirely.
    NONNIL_OPTIONS = {
      custom_action: %i[name display_type verb display_if success_message error_message],
      bulk_action: %i[name display_type display_if success_message error_message],
      importable: %i[class_name importer_type page_configuration],
      nested_form_field: %i[
        grid_column_count default_view_type display_if is_creatable is_deletable
        is_positionable is_clonable show_serial_numbers
      ],
      filter: %i[display_if],
      alert: %i[display_if],
      alert_box: %i[display_if],
      table: %i[display_if]
    }.freeze

    # `execution_mode`/`alert_type` silently fall back to defaults on bad
    # values — :warning; the rest are validated and raise — :error.
    ACTION_VALUE_ENUMS = {
      display_type: {values: DISPLAY_TYPES, severity: :error},
      route_type: {values: ROUTE_TYPES, severity: :error},
      verb: {values: HTTP_VERBS, severity: :error},
      alert_type: {values: ALERT_TYPES, severity: :warning},
      execution_mode: {values: EXECUTION_MODES, severity: :warning}
    }.freeze

    ACTION_BLOCK_METHODS = %i[index show new edit dashboard tab step custom_action bulk_action form
      importable].freeze

    # Blocks whose body evaluates with `self` still on the Catalyst::Model —
    # model-level methods work inside all of them. `action_group` just
    # `yield`s under `@current_group`, so its body is a model context too.
    MODEL_EVAL_CONTEXTS = Set[:_top, :on_submit, :action_group] + ACTION_BLOCK_METHODS

    # Blocks that evaluate on an entity object (Section/Row/NestedField/
    # Table). A Model-only method inside one raises NoMethodError, not a
    # silent no-op — the cop reports :error, not :warning.
    ENTITY_CONTEXTS = Set[:section, :show_section, :nested_form_section, :nested_form_field, :row, :table, :transition].freeze

    # The nearest enclosing DSL block method each call is allowed inside.
    # `:_top` = directly under `catalyst do`. Anything else raises
    # NoMethodError/ArgumentError at boot (:error) or is silently ignored
    # (:warning, CONTEXT_WARNINGS below).
    CONTEXT_PARENTS = {
      index: Set[:_top],
      show: Set[:_top],
      new: Set[:_top],
      edit: Set[:_top],
      destroy: Set[:_top],
      dashboard: Set[:_top],
      tab: Set.new(MODEL_EVAL_CONTEXTS),
      importable: Set.new(MODEL_EVAL_CONTEXTS),
      step: Set[:new, :edit],
      action_group: Set.new(MODEL_EVAL_CONTEXTS),
      custom_action: Set[:index, :show, :action_group, :tab, :new, :edit],
      # `bulk_action` never reads `@current_action`/`@current_group` — a
      # top-level call registers fine (it just lands outside the group).
      bulk_action: Set[:_top, :index, :show, :tab],
      # `actions`/`mcp_actions` are plain model methods — legal wherever the
      # block still evaluates on the model; inside an entity block they are a
      # NoMethodError, which the error path reports.
      actions: Set.new(MODEL_EVAL_CONTEXTS),
      mcp_actions: Set.new(MODEL_EVAL_CONTEXTS),
      # Inside `nested_form_field` the block still evaluates on the Section —
      # every Section method works there. A state machine `transition` block
      # runs inside its form's Section, so it accepts the same methods.
      row: Set[:index, :show, :new, :edit, :dashboard, :tab, :step, :custom_action, :bulk_action, :section,
        :show_section, :nested_form_section, :form, :importable, :nested_form_field, :transition],
      section: Set[:index, :show, :new, :edit, :dashboard, :tab, :step, :custom_action, :bulk_action, :row,
        :form, :importable],
      show_section: Set[:index, :show, :new, :edit, :dashboard, :tab, :step, :custom_action, :bulk_action, :row,
        :form, :importable],
      nested_form_section: Set[:index, :show, :new, :edit, :dashboard, :tab, :step, :custom_action, :bulk_action,
        :row, :form, :importable, :section, :show_section, :nested_form_section, :nested_form_field, :transition],
      nested_form_field: Set[:section, :show_section, :nested_form_section, :nested_form_field, :transition],
      table: Set[:section, :show_section, :nested_form_section, :nested_form_field, :transition],
      field: Set[:section, :show_section, :nested_form_section, :row, :nested_form_field, :transition],
      form_field: Set[:section, :show_section, :nested_form_section, :row, :nested_form_field, :transition],
      chart: Set[:section, :show_section, :nested_form_section, :row, :nested_form_field, :transition],
      metric_card: Set[:section, :show_section, :nested_form_section, :row, :nested_form_field, :transition],
      alert: Set[:row],
      alert_box: Set[:index, :show, :new, :edit, :dashboard, :tab, :step, :custom_action, :bulk_action,
        :section, :show_section, :nested_form_section, :nested_form_field, :form, :importable, :transition],
      column: Set[:index, :tab, :table],
      all_db_columns: Set[:index],
      filter: Set[:_top, :index, :dashboard, :tab],
      paginate: Set[:table],
      sort: MODEL_EVAL_CONTEXTS + [:table],
      kanban_view: Set.new(ACTION_BLOCK_METHODS),
      calendar_view: Set.new(ACTION_BLOCK_METHODS),
      page_title: Set.new(ACTION_BLOCK_METHODS),
      page_description: Set.new(ACTION_BLOCK_METHODS),
      title_icon: Set.new(ACTION_BLOCK_METHODS),
      scope_list: Set.new(ACTION_BLOCK_METHODS),
      eager_load_associations: Set.new(ACTION_BLOCK_METHODS),
      form: Set[:custom_action, :bulk_action],
      # `form`'s block yields with `self` on the Model, so `on_submit` (a
      # singleton method defined on the model) works nested inside it.
      on_submit: Set[:custom_action, :bulk_action, :form],
      icon_name: Set.new(MODEL_EVAL_CONTEXTS),
      display_name: Set.new(MODEL_EVAL_CONTEXTS),
      visible_on_sidebar: Set.new(MODEL_EVAL_CONTEXTS),
      comments_tab: Set.new(MODEL_EVAL_CONTEXTS),
      policy_scopes: Set.new(MODEL_EVAL_CONTEXTS),
      default_scopes: Set.new(MODEL_EVAL_CONTEXTS),
      additional_permitted_fields: Set.new(MODEL_EVAL_CONTEXTS),
      override_policy: Set.new(MODEL_EVAL_CONTEXTS),
      global_search_fields: Set.new(MODEL_EVAL_CONTEXTS),
      mcp_enabled: Set.new(MODEL_EVAL_CONTEXTS),
      description: Set.new(MODEL_EVAL_CONTEXTS)
    }.freeze

    # `custom_action` reads `@current_action` (`parent: @current_action.name`),
    # which action blocks leave set after they finish — so it is legal under
    # `catalyst do` or inside an `action_group` only *after* a preceding
    # action block. With none preceding, `nil.name` crashes at boot.
    TOP_NEEDS_PRIOR_ACTION = Set[:custom_action].freeze

    # Methods that leave `@current_action` set — `importable`/`form` restore
    # the previous value so they don't qualify; `action_group` sets
    # `@current_group` instead. `custom_action` counts because it crashes on a
    # nil slot itself, so a surviving call proves the slot was set. A
    # `bulk_action` only qualifies when its `display_type` repoints the slot
    # (`:form_modal`) — the cop gates on FORM_DISPLAY_TYPES for that.
    PRIOR_ACTION_METHODS = %i[index show new edit destroy dashboard tab custom_action bulk_action].freeze

    # Block methods that establish a DSL eval context — BlockContext resolves a
    # call's parent against this list, skipping dead blocks (`sort`, `filter`)
    # and eager iterators (`FIELDS.each {}`) which keep the outer context.
    DSL_PARENT_BLOCKS = %i[
      catalyst cm_admin index show new edit dashboard tab step section show_section nested_form_section
      row nested_form_field table custom_action bulk_action action_group form on_submit importable
      state_machine transition
    ].freeze

    # Methods silently ignored (not crashing) when used outside their allowed
    # contexts — the cop reports a warning instead of an error. `bulk_action`
    # registers on the action list wherever it is called, so outside its
    # documented parents only the *placement* is ignored (e.g. inside an
    # `action_group` the group name never lands on it).
    CONTEXT_WARNINGS = Set[
      :column, :filter, :all_db_columns, :kanban_view, :calendar_view, :page_title, :page_description,
      :title_icon, :scope_list, :eager_load_associations, :bulk_action
    ].freeze

    # Model-level methods that never read `@current_action` — a call following
    # an action-swapping method misroutes only if it routes through that state,
    # so these are safe followers (`sort` and the config setters write model
    # ivars; the action-block methods set `@current_action` themselves).
    NON_ROUTING_METHODS = Set[
      :index, :show, :new, :edit, :destroy, :dashboard, :tab, :custom_action, :bulk_action,
      :importable, :action_group, :actions, :sort, :icon_name, :display_name, :visible_on_sidebar,
      :comments_tab, :policy_scopes, :default_scopes, :additional_permitted_fields, :override_policy,
      :global_search_fields, :mcp_enabled, :description
    ].freeze

    # Methods that point `@current_action` at a different action — calls that
    # route through it (anything not in NON_ROUTING_METHODS) misroute when they
    # follow the mutator in the same block, so the cop warns there. That holds
    # even inside a documented parent (`custom_action` mid-`index` still steals
    # following `column`s). As the last routed statement of its block a mutator
    # can't misroute, so it's allowed — the value set lists non-documented
    # parents tolerated in that case. `importable` and `action_group` are
    # excluded: `importable` restores `@current_action` before returning and
    # `action_group` only yields, so neither can misroute a following call.
    # `form` restores `@current_action` too, but a `form` nested in `form`
    # restores to the *parent* action — the outer `form`'s own restore then
    # leaves `nil` — so it stays a hard context error rather than a mutator.
    # `index`/`show`/`new`/`edit`/`destroy`/`dashboard` always repoint the slot
    # (the cop exempts same-method nesting — `index` inside `index` resolves
    # back to the same action and can't misroute).
    NESTED_ACTION_PARENTS = MODEL_EVAL_CONTEXTS - Set[:_top]
    CONTEXT_WARNING_PARENTS = {
      custom_action: Set[:dashboard, :step, :form, :importable, :custom_action, :bulk_action, :on_submit],
      bulk_action: Set[:dashboard, :new, :edit, :step, :form, :importable, :custom_action, :bulk_action,
        :on_submit],
      tab: NESTED_ACTION_PARENTS,
      index: NESTED_ACTION_PARENTS,
      show: NESTED_ACTION_PARENTS,
      new: NESTED_ACTION_PARENTS,
      edit: NESTED_ACTION_PARENTS,
      destroy: NESTED_ACTION_PARENTS,
      dashboard: NESTED_ACTION_PARENTS
    }.freeze

    # Blocks that look up a pre-created action via `Action.find_by` and call
    # `set_values` on it — with no prior `actions` call they raise
    # `NoMethodError` on `nil` at boot. `dashboard`/`tab` self-create and are
    # exempt (`tab` only when `action_name` is non-blank).
    ACTION_LOOKUP_METHODS = Set[:index, :show, :new, :edit, :destroy].freeze

    # Methods whose block is required — bare calls hit an unguarded `yield` /
    # `instance_eval(&)` and raise LocalJumpError at boot. `custom_action` /
    # `bulk_action` are excluded: they only yield for form display types
    # (checked separately).
    BLOCK_REQUIRED_METHODS = Set[
      :index, :show, :new, :edit, :dashboard, :step, :action_group, :row, :nested_form_field, :form
    ].freeze

    # Methods that take a block but runtime discards it (no yield).
    DEAD_BLOCK_METHODS = Set[:destroy, :field, :form_field, :column, :filter, :sort, :paginate, :alert_box, :alert,
      :page_title, :page_description, :title_icon, :kanban_view, :calendar_view, :scope_list, :eager_load_associations,
      :all_db_columns, :actions, :mcp_actions, :comments_tab, :icon_name, :display_name, :visible_on_sidebar,
      :policy_scopes, :default_scopes, :additional_permitted_fields, :override_policy, :global_search_fields,
      :mcp_enabled, :description].freeze

    # Methods whose block is stored and called later at request time — calls
    # inside are request-time code on a different `self`, not DSL
    # declarations. `form` is NOT here: its block evaluates on the model.
    PAYLOAD_BLOCK_METHODS = Set[:on_submit, :chart, :metric_card].freeze

    # Card/constraint rules for `column` inside index:
    # at most one lockable, one card_image, one card_title, two card_footer.
    COLUMN_UNIQUE_FLAGS = %i[lockable card_image card_title].freeze
    COLUMN_MAX_TWO_FLAGS = %i[card_footer].freeze

    FORM_DISPLAY_TYPES = Set[:form_modal, :form_page].freeze
  end
end

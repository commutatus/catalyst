module Catalyst
  module Models
    module DslMethod
      extend ActiveSupport::Concern

      # Create a table for index page with pagination.
      #
      # @param display_name [String] the display name of page
      # @param page_title [String] the title of page
      # @param page_description [String] the description of page
      # @param partial [String] the partial path of page
      # @param view_type [Symbol] view type of page +:table+, +:card+, +:kanban+ or +:calendar+
      # @example Index page
      #  index do
      #    page_title 'Post'
      #    column :title
      #    column :created_at, field_type: :date, format: '%d %b, %Y'
      #    column :updated_at, field_type: :date, format: '%d %b, %Y', header: 'Last Updated At'
      #  end
      # rdoc-image:/public/examples/ct_index.png
      def index(display_name: nil, page_title: nil, page_description: nil, partial: nil, view_type: :table)
        @current_action = Catalyst::Models::Action.find_by(self, name: "index")
        @current_action.set_values(display_name, page_title, page_description, partial, nil, view_type)
        yield
      end

      # Create a dashboard page with widgets, filters, and sortable columns
      #
      # @param name [Symbol, String] the name of the dashboard action (default: 'dashboard')
      # @param display_name [String] the display name of page
      # @param page_title [String] the title of page
      # @param page_description [String] the description of page
      # @param partial [String] the partial path of page
      # @param show_on_index [Boolean] adds a button linking to this dashboard to the index page's top bar,
      #   labelled with +display_name+ and drawn with +icon_name+, with the other index actions.
      #   Shown only to users allowed to open the dashboard.
      #
      # @example Single dashboard page
      #  dashboard do
      #    page_title 'User Dashboard'
      #    filter %i[email first_name last_name], :search, placeholder: 'Search'
      #    filter :ct_role_id, :single_select, helper_method: :select_options_for_ct_role
      #
      #    sort column: 'updated_at', display_name: 'Last Updated At'
      #    sort column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc'
      #
      #    row do
      #      section 'Charts' do
      #        chart :chart_data, chart_type: :pie_chart
      #      end
      #      section 'Metrics' do
      #        metric_card :summary_data, title: 'Summary'
      #      end
      #    end
      #
      #    row do
      #      section 'Tables' do
      #        table 'Recent Activity', associated_model_name: 'User' do
      #          column :full_name
      #          column :email
      #        end
      #      end
      #    end
      #  end
      #
      # @example Multiple named dashboards
      #  dashboard :dashboard_user, display_name: 'User Dashboard' do
      #    # ... dashboard configuration
      #  end
      #
      #  dashboard :dashboard_admin, display_name: 'Admin Dashboard' do
      #    # ... dashboard configuration
      #  end
      #
      # @example A dashboard button on the index page
      #  dashboard :dashboard_user, display_name: 'Dashboard', icon_name: 'fa-solid fa-chart-line', show_on_index: true do
      #    # ... dashboard configuration
      #  end
      def dashboard(name, display_name: nil, icon_name: nil, page_title: nil, page_description: nil, partial: nil,
        show_on_index: false)
        show_on_index = valid_show_on_index(show_on_index)
        @current_action = Catalyst::Models::Action.find_by(self, name: name.to_s)

        unless @current_action
          @current_action = Catalyst::Models::Action.new(
            name: name.to_s,
            verb: :get,
            path: name.to_s,
            action_type: :dashboard,
            icon_name:
          )
          @available_actions << @current_action
        end

        page_title ||= display_name || "#{ar_model.model_name.plural.titleize} Dashboard"
        @current_action.set_values(display_name, page_title, page_description, partial)
        @current_action.show_on_index = show_on_index
        yield
      end

      # Create a view for show page
      #
      # @param display_name [String] the display name of page
      # @param page_title [String | Symbol] the title of page, if symbol passed, it will be a method name on model
      # @param page_description [String] the description of page
      # @param partial [String] the partial path of page
      #
      # @example Showing page
      #   show page_title: :title do
      #     tab :profile, '' do
      #       section 'Post Details' do
      #         field :title
      #         field :body, field_type: :rich_text
      #         field :is_featured
      #         field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
      #       end
      #     end
      #   end
      def show(display_name: nil, page_title: nil, page_description: nil, partial: nil)
        @current_action = Catalyst::Models::Action.find_by(self, name: "show")
        @current_action.set_values(display_name, page_title, page_description, partial)
        yield
      end

      # Create a form for edit action
      #
      # @param display_name [String] the display/button name of page
      # @param page_title [String] or [Symbol] the title of page, if symbol passed, it will be a method name on model
      # @param page_description [String] the description of page
      # @param partial [String] the partial path of page
      # @param redirect_to [Proc, nil] A lambda that takes the current object and redirect to path after update
      # @param dynamic [Boolean, Proc] run the block on each request with +record+ and +associated_record+;
      #   a proc called with the same two values decides it per record. Every section of a dynamic form is dynamic.
      #
      # @example Editing page with a redirect
      #   edit(display_name: 'Edit Post', page_title: "Edit Post", page_description: 'Enter all details to edit Post', redirect_to: ->(current_object) { "/pages/#{current_object.id}" }) do
      #     section 'Details' do
      #       form_field :title, input_type: :string
      #       form_field :body, input_type: :rich_text
      #     end
      #   end
      #  Create a form field for form
      #  @param form_field [String] the name of field
      #  @param input_type [Symbol] the type of field, +:integer+, +:decimal+, +:string+, +:single_select+, +:multi_select+, +:date+, +:datetime+, +:text+, +:switch+, +:custom_single_select+, +:checkbox_group+, +:radio_button+, +:custom_string+, +:custom_date+, +:radio_button_group+
      #  @param is_required [Boolean] the field is required or not, or can be set automatically based on model validation
      #  For understanding difference between switch and check_box, refer to https://blog.uxtweak.com/checkbox-vs-toggle-switch/
      def edit(display_name: "Edit", page_title: nil, page_description: nil, partial: nil, redirect_to: nil, display_if: ->(_arg) { true },
        dynamic: false, &)
        @current_action = Catalyst::Models::Action.find_by(self, name: "edit")
        page_title ||= "Edit #{formatted_name.pluralize}"
        @current_action.set_values(display_name, page_title, page_description, partial, redirect_to, :table, display_if:)
        define_form(dynamic, &)
      end

      # Create a form for new action
      #
      # @param display_name [String] the display/button name of page
      # @param page_title [String] the title of page
      # @param page_description [String] the description of page
      # @param partial [String] the partial path of page
      # @param redirect_to [Proc, nil] A lambda that takes the current object and redirect to path after create
      # @param allow_create_action [Proc] A lambda that determines if the Add button (create/new action) should be shown
      # @param dynamic [Boolean, Proc] run the block on each request with +record+ and +associated_record+;
      #   a proc called with the same two values decides it per record. Every section of a dynamic form is dynamic.
      #
      # @example Creating a new page with a redirect
      #   new(display_name: 'Add Post', page_title: "Add Post", page_description: 'Enter all details to add Post', redirect_to: ->(current_object) { "/pages/#{current_object.id}" }) do
      #     section 'Details' do
      #       form_field :title, input_type: :string
      #       form_field :body, input_type: :rich_text
      #     end
      #   end
      #  Create a form field for form
      #  @param form_field [String] the name of field
      #  @param input_type [Symbol] the type of field, +:integer+, +:decimal+, +:string+, +:single_select+, +:multi_select+, +:date+, +:datetime+, +:text+, +:switch+, +:custom_single_select+, +:checkbox_group+, +:radio_button+, +:custom_string+, +:custom_date+, +:radio_button_group+
      #  @param is_required [Boolean] the field is required or not, or can be set automatically based on model validation
      #  For understanding difference between switch and check_box, refer to https://blog.uxtweak.com/checkbox-vs-toggle-switch/
      def new(display_name: "Add", page_title: nil, page_description: nil, partial: nil, redirect_to: nil, allow_create_action: -> { true },
        dynamic: false, &)
        @current_action = Catalyst::Models::Action.find_by(self, name: "new")
        @current_action.set_values(display_name, page_title, page_description, partial, redirect_to)
        @current_action.allow_create_action = allow_create_action
        define_form(dynamic, &)
      end

      # Configure destroy action
      # @param display_name [String] the display/button name of action
      # @param page_title [String] the title of page
      # @param page_description [String] the description of page
      # @param confirmation_text [String] the confirmation button text
      # @param partial [String] the partial path of page
      # @param display_if [Proc] A lambda that takes the current object and return true or false
      # @example Configure destroy action
      #   destroy page_title: 'Delete Request', page_description: 'Delete a request', confirmation_text: 'Destroy'
      def destroy(display_name: "Delete", page_title: nil, page_description: nil, confirmation_text: "Delete", partial: nil,
        display_if: ->(_arg) { true })
        @current_action = Catalyst::Models::Action.find_by(self, name: "destroy")
        @current_action.set_values(display_name, page_title, page_description, partial, nil, :table, confirmation_text:, display_if:)
      end

      # Set page title for current action
      # @param title [String] the title of page
      def page_title(title)
        return unless @current_action

        @current_action.page_title = title
      end

      # Set page description for current action
      # @param description [String] the description of page
      def page_description(description)
        return unless @current_action

        @current_action.page_description = description
      end

      # Configure an optional icon button rendered next to the page title in the header
      # @param icon_name [String] the icon class for the button (e.g. 'fa-solid fa-circle-info')
      # @param url [String] the URL the icon button links to (e.g. a video or document)
      # @param tooltip [String] the tooltip text describing the button's purpose
      # @param display_if [Proc] optional lambda controlling the button's visibility
      def title_icon(icon_name: nil, url: nil, tooltip: nil, display_if: nil)
        return unless @current_action

        @current_action.title_icon = {icon_name:, url:, tooltip:, display_if:}.compact
      end

      # Set kanban view for current action
      # @param column_name [String] the name of column
      # @param exclude [Array] the array of fields to exclude
      # @param only [Array] the array of fields to include
      def kanban_view(column_name, exclude: [], only: [])
        return unless @current_action

        @current_action.kanban_attr[:column_name] = column_name
        @current_action.kanban_attr[:exclude] = exclude
        @current_action.kanban_attr[:only] = only
      end

      # Add a month calendar view to the index page.
      def calendar_view(date_field:, end_field: nil, color_by: nil)
        return unless @current_action

        calendar = @current_action.calendar_attr
        calendar[:date_field] = date_field.to_sym
        calendar[:end_field] = end_field.to_sym if end_field.present?
        calendar[:color_by] = color_by.to_sym if color_by.present?
        resolve_calendar_badge_class
      end

      def resolve_calendar_badge_class
        calendar = @current_action.calendar_attr
        return if calendar[:badge_class].present? || calendar[:color_by].blank?

        column = Array(@available_fields[@current_action.name.to_sym]).find do |field|
          field.is_a?(Catalyst::Models::Column) && field.field_name.to_s == calendar[:color_by].to_s
        end
        calendar[:badge_class] = column.badge_class.to_h.with_indifferent_access if column&.badge_class.present?
      end
      private :resolve_calendar_badge_class

      # Set scopes for current action
      # @param scopes [Array] the array of scopes
      def scope_list(scopes = [])
        return unless @current_action

        @current_action.scopes = scopes
      end

      # Create a new tab on show page.
      #
      # @param tab_name [String] or [Symbol] the name of tab
      # @param action_name [String] the name of action
      # @param associated_model [String] the name of associated model
      # @param layout_type [String] the layout type of tab, +ct_association_index+, +ct_association_show+
      # @param layout [String] the layout of tab
      # @param partial [String] the partial path of tab
      # @param display_if [Proc] A lambda that takes the current object and return true or false
      # @param view_type [Symbol] view type of page +:table+ or +:card+
      # @param show_count [Boolean] show count of records in tab, default is true
      # @param associated_model_name [String] the name of associated model, if not provided, it will be the child_records class name
      # @param relationship_type [Symbol] the type of relationship, +:has_many+ or +:has_one+
      # @param group_name [String] or [Symbol] group this tab under a dropdown menu with other tabs sharing the name
      #
      # @example Creating a tab with has_many relationship
      #   tab :comments, 'comment', associated_model: 'comments', layout_type: 'ct_association_index', show_count: true do
      #     column :message
      #   end
      #
      # @example Creating a tab with has_one relationship
      #   tab :profile, 'profile', associated_model: 'profile', layout_type: 'ct_association_show',
      #       relationship_type: :has_one, show_count: false
      #
      # @example Grouping tabs under one nav item
      #   tab :booths, 'booths', associated_model: 'booths', group_name: 'Booth Management'
      #   tab :booth_categories, 'booth_categories', associated_model: 'booth_categories', group_name: 'Booth Management'
      def tab(tab_name, action_name, associated_model: nil, layout_type: nil, layout: nil, partial: nil,
        display_if: nil, show_count: true, view_type: nil, associated_model_name: nil,
        allow_create_action: -> { true }, eager_load_associations: nil, relationship_type: :has_many,
        group_name: nil, &block)
        action_name = action_name.to_s.delete(" ").underscore
        if action_name.to_s == ""
          @current_action = Catalyst::Models::Action.find_by(self, name: "show")
          @available_tabs << Catalyst::Models::Tab.new(tab_name, "", display_if, show_count, relationship_type:, group_name:)
        else
          action = Catalyst::Models::Action.new(name: action_name.to_s, verb: :get, path: ":id/#{action_name}",
            layout_type:, layout:, partial:, child_records: associated_model,
            action_type: :tab, display_type: :page, model_name: name, view_type:,
            associated_model_name:, allow_create_action:, eager_load_associations:,
            relationship_type:)
          nested_new_action = Catalyst::Models::Action.new(
            name: "new_#{action_name}", child_records: associated_model, action_type: :tab_scoped,
            associated_model_name:, route_type: "collection"
          )
          nested_export_action = Catalyst::Models::Action.new(
            name: "export_#{action_name}", child_records: associated_model, action_type: :tab_scoped,
            associated_model_name:, route_type: "collection"
          )
          @current_action = action
          @available_actions << action
          @available_actions << nested_new_action
          @available_actions << nested_export_action
          @available_tabs << Catalyst::Models::Tab.new(tab_name, action_name, display_if, show_count, relationship_type:,
            group_name:, &block)
        end
        yield if block
      end

      # Create a new row on page or form.
      # @param display_if [Proc] A lambda that takes the current object and return true or false
      # @param html_attrs [Hash] A hash that contains html attributes
      # @example Creating a row
      #  row(display_if: ->(current_object) { current_object.name == 'John' }, html_attrs: { class: 'row-class' }) do
      #    section 'Details' do
      #      form_field :title, input_type: :string
      #    end
      #  end
      def row(display_if: nil, html_attrs: nil, &)
        row = Catalyst::Models::Row.new(@current_action, self, display_if, html_attrs, &)
        if @current_step
          @current_step.entities << row
        else
          @available_fields[@current_action.name.to_sym] ||= []
          @available_fields[@current_action.name.to_sym] << row
        end
      end

      # Create a new section on page or form.
      # @param section_name [String] the name of section
      # @param display_if [Proc] A lambda that takes the current object and return true or false
      # @param col_size [Integer] the size of column according to grid view
      # @param html_attrs [Hash] A hash that contains html attributes
      # @param dynamic [Boolean, Proc] run the block per record with +record+ and +associated_record+ to declare the
      #   section's fields; a proc called with the same two values decides it per record

      # @example Creating a section
      #  section('Basic Information', display_if: ->(current_object) { current_object.name == 'John' }, col_size: 6, html_attrs: { class: 'section-class' }) do
      #    field :title, input_type: :string
      #  end
      def section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, dynamic: false, &)
        section = Catalyst::Models::Section.new(section_name, @current_action, self, display_if, html_attrs,
          col_size, partial, dynamic:, &)
        if @current_step
          @current_step.entities << section
        else
          @available_fields[@current_action.name.to_sym] ||= []
          @available_fields[@current_action.name.to_sym] << section
        end
      end

      def step(name, &)
        raise ArgumentError, "Step blocks can be used only with new or edit actions" unless %w[new edit].include?(@current_action&.name)

        current_step = Catalyst::Models::Step.new(name, current_action: @current_action, ct_model: self)
        @current_action.steps << current_step
        previous_step = @current_step
        @current_step = current_step
        begin
          instance_eval(&)
        ensure
          @current_step = previous_step
        end
      end

      # @deprecated Use {#section} instead of this method
      def show_section(section_name, display_if: nil, html_attrs: nil, partial: nil, &)
        section(section_name, display_if:, html_attrs:, partial:, &)
      end

      # Create a new column on index layout.
      # @param field_name [String] the name of field
      # @param field_type [Symbol] the type of field, +:association+, +:attachment+, +:badge+, +:boolean+, +:color_picker+, +:custom+, +:date+, +:datetime+, +:decimal+, +:drawer+, +:enum+, +:image+, +:integer+, +:link+, +:link_to_email+, +:link_to_phone+, +:money+, +:money_with_symbol+, +:rich_text+, +:string+, +:text+
      # @param header [String] the header of field
      # @param format [String] the format of field for date field
      # @param helper_method [Symbol] the helper method for field, should be defined in custom_helper.rb file, will take two arguments, +record+ and +field_name+
      # @param export_method [Symbol] the export method for field, should be defined in model, will take no arguments
      # @param height [Integer] the height of field for image field
      # @param width [Integer] the width of field for image field
      # @params custom_link [String] the custom link for field
      # @params badge_class [Hash] the tag class for field, example: { approved: 'ct-badge-green', draft: 'ct-badge-yellow', rejected: 'ct-badge-red' }, this will add css class to tag
      # @params badge_helper_texts [Hash] the helper text shown as a tooltip icon next to the badge, example: { approved: 'Reviewed by admin', rejected: 'Check rejection reason' }
      # @params display_if [Proc] A lambda that takes the current object and return true or false
      # @params no_wrap [Boolean] whether to wrap the content of the field or not. Default false.
      # @params inline_edit [Boolean, Hash] inline editing of the column value in place. On by default for
      #   supported field types; pass +false+ to turn it off. +true+ picks an
      #   editor based on the field type (+:boolean+ -> toggle switch, +:enum+/+:badge+ -> dropdown, otherwise
      #   text input). Pass a hash for finer control, e.g. +{ type: :dropdown, collection: [["Draft", "draft"]] }+.
      #   Requires the +update+ permission; saves through the standard model update flow.
      # @example Creating a column
      #  column('name', field_type: :string)
      #  column('name', inline_edit: true)
      #  column('status', field_type: :badge, inline_edit: { type: :dropdown })
      def column(field_name, options = {})
        return unless @current_action.instance_of?(Catalyst::Models::Action)

        @available_fields[@current_action.name.to_sym] ||= []
        # Filter only Column objects before checking attributes to avoid errors with Section objects
        existing_columns = @available_fields[@current_action.name.to_sym].select { |f| f.is_a?(Catalyst::Models::Column) }
        if @current_action.name == "index"
          raise "Only one column can be locked in a table." if existing_columns.count(&:lockable).positive? && options[:lockable]
          raise "Only one column can be card image in a card view." if existing_columns.count(&:card_image).positive? && options[:card_image]
          raise "Only one column can be card title in a card view." if existing_columns.count(&:card_title).positive? && options[:card_title]
          raise "Only two columns can be card footer in a card view." if existing_columns.count(&:card_footer) >= 2 && options[:card_footer]
        end

        duplicate_columns = existing_columns.filter do |x|
          !x.field_name.is_a?(Array) && x.field_name.to_sym == field_name
        end
        terminate = false

        if duplicate_columns.size.positive?
          duplicate_columns.each do |column|
            if options[:field_type].to_s != "association" || column.association_name.to_s == options[:association_name].to_s
              terminate = true
            end
          end
        end

        return if terminate

        add_to_filter = options[:add_to_filter].nil? || options[:add_to_filter]
        generate_filter_for_columns(field_name, add_to_filter: add_to_filter)

        options[:ar_model] = ar_model unless options.key?(:ar_model)
        @available_fields[@current_action.name.to_sym] << Catalyst::Models::Column.new(field_name, options)
        set_calendar_attributes(field_name, options)
      end

      def set_calendar_attributes(field_name, options)
        return unless @current_action.name == "index"

        calendar = @current_action.calendar_attr
        calendar[:title] = field_name.to_sym if options[:card_title]
        return unless calendar[:color_by].to_s == field_name.to_s && calendar[:badge_class].blank?

        calendar[:badge_class] = options[:badge_class].to_h.with_indifferent_access if options[:badge_class].present?
      end

      # Get all columns for a model for index layout.
      # @param exclude [Array] the array of fields to exclude
      # @example Getting all columns
      #  all_db_columns(exclude: ['id'])
      def all_db_columns(options = {})
        field_names = instance_variable_get(:@ar_model)&.columns&.map { |x| x.name.to_sym }
        if options.include?(:exclude) && field_names
          excluded_fields = ([] << options[:exclude]).flatten.map(&:to_sym)
          field_names -= excluded_fields
        end
        field_names.each do |field_name|
          column field_name
        end
      end

      # Create a new group for actions
      # @param name [String] the name of group
      # @param icon_name [String] the icon name of group, follow font-awesome icon name
      # @param icon_style [String] the icon style of group, follow font-awesome icon style, example: "--fa-primary-color: #fecb3e; --fa-secondary-color: #e63b7a;"
      # @example Creating a group
      #  group 'Basic Information', icon_name: 'fa fa-list', icon_style: 'color: #000000' do
      #    custom_action 'Edit', verb: 'get', display_type: :button, icon_name: 'fa fa-edit', icon_style: 'color: #000000' do
      #      @posts = Post.all
      #    end
      #  end
      def action_group(name, icon_name: "fa fa-list", icon_style: nil)
        previous_group = @current_group
        @current_group = {name:, icon_name:, icon_style:}
        yield
      ensure
        @current_group = previous_group
      end

      # Create a new custom action for model
      # @param name [String] the name of action
      # @param page_title [String] the title of page
      # @param page_description [String] the description of page
      # @param display_name [String] the display name of action
      # @param verb [String] the verb of action, +get+, +post+, +put+, +patch+ or +delete+
      # @param layout [String] the layout of action
      # @param layout_type [String] the layout type of action, +ct_association_index+, +ct_association_show+
      # @param partial [String] the partial path of action
      # @param path [String] the path of action
      # @param display_type [Symbol] the display type of action, +:button+, +:modal+ , +:form_modal+, +:form_page+, +:page+, +:icon_only+
      # @param modal_configuration [Hash] the configuration of modal
      # @param url_params [Hash] the url params of action
      # @param display_if [Proc] A lambda that takes the current object and return true or false
      # @param route_type [String] the route type of action, +member+, +collection+
      # @param icon_name [String] the icon name of action, follow font-awesome icon name
      # @param icon_style [String] the icon style of action, follow font-awesome icon style, example: "--fa-primary-color: #fecb3e; --fa-secondary-color: #e63b7a;"
      # @param group_name [String] the group name of action, all the action with same group name will be grouped together in dropdown.
      # @param alert_type [Symbol] the type of success alert to show. Choices are :flash and :banner. This is only for success messages.
      # @example Creating a custom action with modal
      #   custom_action name: 'approve', route_type: 'member', verb: 'patch', icon_name: 'fa-regular fa-circle-check', path: ':id/approve', display_type: :modal, display_if: lambda(&:draft?), modal_configuration: { title: 'Approve Post', description: 'Are you sure you want approve this post', confirmation_text: 'Approve' } do
      #     post = ::Post.find(params[:id])
      #     post.approved!
      #     post
      #   end
      # @example Creating a custom action with button
      #   custom_action name: 'approve', route_type: 'member', verb: 'patch', icon_name: 'fa-regular fa-circle-check', path: ':id/approve', display_type: :button, display_if: lambda(&:draft?), group_name: 'my action' do
      #     post = ::Post.find(params[:id])
      #     post.approved!
      #     post
      #   end
      # @example Creating a custom action with form modal and form page
      # custom_action name: 'change_password', route_type: 'member', verb: 'get', icon_name: 'fa-solid fa-key',
      # page_title: 'Change Password',
      # path: ':id/change_password', display_type: :form_modal do
      #     form do
      #       section 'Password Details' do
      #         form_field :username
      #         form_field :age_group_id, input_type: :single_select, helper_method: :age_group_type_collection
      #         form_field :cultural_background_ids, input_type: :multi_select, helper_method: :cultural_background_type_collection
      #         form_field :language, input_type: :single_select, helper_method: :language_collection
      #       end
      #     end
      #     on_submit do
      #       @customer = ::Customer.find(params[:id])
      #       @customer.update!(gender_id: params[:customer][:age_group_id])
      #       @customer
      #     end
      # end
      # Note: The form block is mandatory for form modal and form page.
      # Params fields will always be under the parent class, for example: params[:customer][:age_group_id]

      def custom_action(name: nil, page_title: nil, page_description: nil, display_name: nil, verb: nil, layout: nil,
        layout_type: nil, partial: nil, path: nil, display_type: nil, redirect_to: nil,
        modal_configuration: {}, url_params: {}, display_if: ->(_) { true }, route_type: nil,
        icon_name: "fa fa-th-large", icon_style: nil, group_name: nil, success_message: ->(_) {},
        error_message: ->(_, _) {}, alert_type: :flash, show_on_index: true, on: nil,
        show_in: Catalyst::Model::CONFIG_OPTION_NOT_SET, &)
        previous_action = @current_action
        name = name.to_s
        unless on.nil? || DslConstants::ROUTE_TYPES.include?(on.to_s.to_sym)
          raise ArgumentError, "on must be :member or :collection"
        end
        if on && route_type && on.to_s != route_type.to_s
          raise ArgumentError, "on and route_type must describe the same scope"
        end
        route_type = (on || route_type)&.to_s
        parent = on ? nil : @current_action&.name
        raise ArgumentError, "custom_action requires on: :member or :collection" if parent.nil? && route_type.nil?

        path ||= (route_type == "member") ? ":id/#{name}" : name if route_type
        placements = if on || show_in != Catalyst::Model::CONFIG_OPTION_NOT_SET
          custom_action_placements(route_type, display_type, show_in, show_on_index)
        end
        if on && path.to_s.split("/").include?(":id") != (route_type == "member")
          raise ArgumentError, "path must match the action's member or collection scope"
        end
        @action = Catalyst::Models::CustomAction.new(
          page_title:, page_description:,
          name:, display_name:, verb:, layout:,
          layout_type:, partial:, path:,
          parent:, display_type:, display_if:,
          redirect_to:, action_type: :custom, route_type:,
          icon_name:, icon_style:, modal_configuration:,
          model_name: self.name, url_params:, alert_type:,
          show_on_index:, show_in: placements,
          success_message:, error_message:, &
        )
        custom_action = @action
        apply_action_group(custom_action, group_name)
        register_custom_action(custom_action)

        if %i[form_page form_modal].include?(display_type)
          @current_action = custom_action
          define_singleton_method(:on_submit) do |&code_block|
            if display_type == :form_modal
              custom_action.code_block = code_block
            else
              custom_action.verb = :get
              generate_update_action(name, path, verb, redirect_to, route_type, success_message, error_message, &code_block)
            end
          end
          yield
        end
      ensure
        @current_action = previous_action
      end

      # Create a new bulk action for model
      # @param name [String] the name of action
      # @param display_name [String] the display name of action
      # @param display_if [Proc] A lambda that takes the current object and return true or false
      # @param redirection_url [String] the redirection url of action
      # @param icon_name [String] the icon name of action, follow font-awesome icon name
      # @param verb [String] the verb of action, +get+, +post+, +put+, +patch+ or +delete+
      # @param display_type [Symbol] the display type of action, +:page+, +:modal+, +:form_modal+, +:button+, +:icon_only+[deprecated]
      # @param modal_configuration [Hash] the configuration of modal
      # @param route_type [String] the route type of action, +member+, +collection+
      # @param partial [String] the partial path of action
      # @param execution_mode [Symbol] the types of execution mode are +:bulk+, +:individual+ [default +:individual+]
      # @param alert_type [Symbol] the type of success alert to show. Choices are :flash and :banner. This is only for success messages.
      # @example Creating a bulk action
      #   bulk_action name: 'approve', display_name: 'Approve', display_if: lambda { |arg| arg.draft? }, redirection_url: '/posts', icon_name: 'fa-regular fa-circle-check', verb: :patch, display_type: :modal, modal_configuration: { title: 'Approve Post', description: 'Are you sure you want approve this post', confirmation_text: 'Approve' }, execution_mode: :individual do
      #     posts = ::Post.where(id: params[:ids])
      #     posts.each(&:approved!)
      #     posts
      #   end
      # @example Creating a bulk action with form modal
      #   bulk_action name: 'approve', display_name: 'Approve', display_if: lambda { |arg| arg.draft? }, redirection_url: '/posts', icon_name: 'fa-regular fa-circle-check', verb: :patch, display_type: :form_modal, modal_configuration: { title: 'Approve Post', confirmation_text: 'Approve' }, execution_mode: :individual do
      #    form do
      #      section 'Comment' do
      #        form_field :comment
      #      end
      #    end
      #    on_submit do |id|
      #      post = ::Post.find(id)
      #      post.approved!
      #      post
      #    end
      #   end
      def bulk_action(name: nil, display_name: nil, display_if: ->(_) { true }, redirection_url: nil, icon_name: nil,
        verb: nil, display_type: nil, modal_configuration: {}, route_type: nil, partial: nil, icon_style: nil,
        execution_mode: :individual, success_message: ->(_arg) {}, error_message: ->(_arg) {}, alert_type: :banner,
        group_name: nil, &)
        previous_action = @current_action
        bulk_action = Catalyst::Models::BulkAction.new(
          name: name.to_s, display_name:, display_if:, modal_configuration:,
          redirection_url:, icon_name:, action_type: :bulk_action,
          execution_mode:, verb:, display_type:, route_type:, partial:,
          model_name: self.name, icon_style:, success_message:, error_message:, alert_type:, &
        )
        apply_action_group(bulk_action, group_name)
        register_custom_action(bulk_action)
        if display_type == :form_modal
          @action = bulk_action
          @current_action = bulk_action
          define_singleton_method(:on_submit) do |&code_block|
            bulk_action.code_block = code_block
          end
          yield
        end
      ensure
        @current_action = previous_action
      end

      # Create a new filter for model
      # @param db_column_name [String] the name of column
      # @param filter_type [String] the type of filter, +:date+, +:multi_select+, +:range+, +:search+, +:single_select+, +:string+
      # @param placeholder [String] the placeholder of filter
      # @param helper_method [String] the helper method for filter, should be defined in custom_helper.rb file
      # @param filter_with [Symbol] filter with scope name on model
      # @param active_by_default [Boolean] make filter active by default
      # @param allow_select_all_option [Boolean] show a "(Select All)" option in multi_select that checks every option, default true
      # @param default_value [Proc] the default value lambda for the filter when no filter params are provided
      # @param fetch_config [Hash, Proc] lazily fetch options for single_select or multi_select via a model scope,
      #   same as form fields: { model:, scope_name:, dependent_fields:, title_method:, value_method:, override_search: }.
      #   The scope receives search: and the dependent filters' current selections; dependent_fields name other
      #   filters' db_column_name. Typed queries are also filtered through the model's index :search filters — the
      #   same search global search uses — unless override_search: true leaves searching to the scope alone.
      #   A lambda returning the hash is also supported and is called with Current.user.
      # @example Creating a filter
      #  filter('name', :search)
      #  filter('created_at', :date)
      #  filter('status', :single_select, helper_method: :status_collection)
      #  filter('status', :multi_select,  helper_method: :status_collection)
      #  filter('is_active', :single_select, helper_method: :ct_boolean_filter_options)
      #  filter('age', :range)
      #  filter('email', :string)
      #  filter('user_id', :single_select, fetch_config: { model: 'User', scope_name: 'catalyst_search' })
      #  filter('user_id', :single_select, fetch_config: ->(user) { { model: 'User', scope_name: user.admin? ? 'catalyst_search' : 'catalyst_search_team' } })
      # @example Creating a filter with default value lambda
      #  filter('status', :single_select, helper_method: :status_collection, default_value: -> { 'draft' })
      #  filter('category', :multi_select, helper_method: :category_collection, default_value: -> { ['A', 'B'] })
      #  filter('created_at', :date, default_value: -> { "#{30.days.ago.to_date} to #{Date.today}" })
      #  filter('user_id', :single_select, helper_method: :user_collection, default_value: -> { Current.user.id })
      def filter(db_column_name, filter_type = nil, options = {})
        filter_type = default_filter_type(db_column_name, filter_type)
        # Add filter to current action instead of model
        if @current_action
          @current_action.filters ||= []
          @current_action.filters << Catalyst::Models::Filter.new(db_column_name:, filter_type:, options:)
        else
          # Fallback to model level for backward compatibility
          @filters << Catalyst::Models::Filter.new(db_column_name:, filter_type:, options:)
        end
      end

      # Adds a new alert to the current section.
      #
      # @param [String, nil] header The title text for the alert.
      # @param [String, nil] body A string to display as the body of the alert.
      # @param [Symbol, nil] type The type of alert. Accepts one of the following symbols: :info, :success, :danger, :warning.
      # @param [String, nil] partial The path to a custom partial or HTML for the alert.
      # @param [Proc, nil] display_if A lambda function that determines whether the alert should be shown. Should return a boolean.
      # @param [Hash] html_attrs Additional HTML attributes to apply to the alert. Has no effect on partials.
      #
      # @example Basic info alert
      #   alert_box(header: "Information", body: "This is an informational message.", type: :info)
      #
      # @example Basic info alert with custom body
      #   alert_box(header: "Information", body: "This is an informational message. <br>This is a break text", type: :info)
      #
      # @example Alert with custom partial
      #   alert_box(partial: "/users/sessions/alert", display_if: ->(arg) { arg.present? })
      #
      # @example Alert with conditional display and custom HTML attributes
      #   alert_box(
      #     header: "Warning",
      #     body: "Please review your submission.",
      #     type: :warning,
      #     display_if: ->(user) { user.submissions.any?(&:incomplete?) },
      #     html_attrs: { id: "submission-warning", data: { turbo_frame: "warnings" } }
      #   )
      #
      # @note Alerts cannot be placed inside nested sections. If added within a nested section,
      #   the alert will appear on the wrapped show_section.
      # @note Only the specified types (info, success, danger, warning) are supported.
      #   Any other type will default to a standard div.
      #
      # @see file:docs/AddingAlert.md For more information on how to add alerts to your model.
      #
      def alert_box(header: nil, body: nil, type: nil, icon_name: nil, partial: nil, partial_locals: {},
        display_if: ->(_arg) { true }, html_attrs: {})
        @current_action.alerts << Catalyst::Models::Alert.new(header:, body:, type:, icon_name:, partial:,
          partial_locals:, display_if:, html_attrs:)
      end

      # Configure a sortable column for the model.
      # Call once per column to add multiple sort options.
      # @note default sort direction will be ascending
      # @param column [String] the database column name
      # @param display_name [String] the display name for the sort option
      # @param default [Boolean] whether this is the default sort column
      # @param default_direction [String] ('asc') default sort direction ('asc' or 'desc')
      # @param datatype [String] the SQL datatype for JSONB columns (e.g., 'TIMESTAMP', 'INTEGER')
      # @param sort_with [Symbol] custom scope method name on the model for custom sorting logic
      # @param display_if [Proc] condition to display this sort option
      #
      # @example Sortable columns
      #   sort column: 'id', display_name: 'ID'
      #   sort column: 'updated_at', display_name: 'Last Updated At'
      #
      # @example Sortable columns with default column and direction
      # verified_at is a JSONB column, so we need to specify the datatype
      #   sort column: 'id', display_name: 'ID', default: true, default_direction: 'desc'
      #   sort column: 'updated_at', display_name: 'Last Updated At'
      #   sort column: 'verified_at', display_name: 'Verified At', datatype: 'TIMESTAMP'
      #
      # @example Sortable column with display_if condition
      #   sort column: 'id', display_name: 'ID'
      #   sort column: 'created_at', display_name: 'Created At', display_if: ->(obj) { current_user.admin? }
      #
      # @example Sortable column with custom sort logic
      #   sort column: 'request_due_date', display_name: 'Request Due Date',
      #                   sort_with: :sort_by_due_date_nulls_first
      #   # In your model, define the scope:
      #   # scope :sort_by_due_date_nulls_first, ->(direction) {
      #   #   order(Arel.sql("request_due_date #{direction} NULLS FIRST"))
      #   # }
      def sort(column:, display_name: nil, default: false, default_direction: nil,
        datatype: nil, sort_with: nil, display_if: nil)
        @sort_columns ||= []
        @sort_columns.reject! { |col| col.column == column.to_s }
        @sort_columns << Catalyst::Models::Sort.new(column:, display_name:, default:, default_direction:,
          datatype:, sort_with:, display_if:)
      end

      # Configure Eager load associations for action
      # This will help us avoid N+1 queries
      #
      # @example Eager load associations
      #  eager_load_assocations [:association_name]
      #  eager_load_assocations [:constant]
      #
      def eager_load_associations(associations = [])
        @current_action.eager_load_associations = associations if @current_action
      end

      private

      def register_custom_action(action)
        raise ArgumentError, "Action name cannot be blank" if action.name.blank?

        if @available_actions.any? { |existing| existing.name.to_s == action.name.to_s }
          raise ArgumentError, "Action #{action.name} is already defined for #{name}"
        end
        @available_actions << action
      end

      def apply_action_group(action, group_name)
        action.group_name = group_name if group_name.present?
        return unless @current_group

        action.group_name = @current_group[:name]
        action.group_icon_name = @current_group[:icon_name]
        action.group_icon_style = @current_group[:icon_style]
      end

      def custom_action_placements(route_type, display_type, show_in, show_on_index)
        allowed = case route_type
        when "member" then %i[index_row show_header]
        when "collection" then %i[index_header]
        else raise ArgumentError, "on must be :member or :collection"
        end
        if show_in == Catalyst::Model::CONFIG_OPTION_NOT_SET
          return [] if display_type.to_s == "route"

          return show_on_index ? allowed : allowed - [:index_row]
        end
        if !show_in.is_a?(Array) || show_in.any? { |placement| !placement.is_a?(String) && !placement.is_a?(Symbol) }
          raise ArgumentError, "show_in must be an array of action placements"
        end
        placements = show_in.map(&:to_sym).uniq
        if (placements - allowed).any? || (display_type.to_s == "route" && placements.any?)
          raise ArgumentError, "show_in does not match the action's scope or display type"
        end
        placements
      end

      def valid_show_on_index(value)
        return value if [nil, true, false].include?(value)

        raise ArgumentError, "show_on_index must be true or false, got #{value.inspect}"
      end

      def generate_update_action(name, path, verb, redirect_to, route_type, success_message, error_message, &)
        return unless block_given?

        @update_action = Catalyst::Models::CustomAction.new(
          name: "#{name}_update",
          path:,
          redirect_to:,
          route_type:,
          verb: verb.presence || :post,
          success_message:,
          error_message:,
          action_type: :custom,
          parent: name,
          display_if: @action.display_if,
          display_type: :route,
          show_in: [], model_name: self.name,
          &
        )

        register_custom_action(@update_action)
      end

      def generate_filter_for_columns(field_name, add_to_filter: true)
        return unless add_to_filter

        existing_filters = @current_action&.filters || @filters || []
        return if existing_filters.find { |filter| filter.db_column_name.to_s == field_name.to_s }.present?

        if ar_model.defined_enums.key?(field_name.to_s)
          filter(field_name, :multi_select)
        elsif ar_model.columns_hash[field_name.to_s]&.type == :boolean
          filter(field_name, :single_select, helper_method: :ct_boolean_filter_options)
        elsif %i[date datetime].include?(ar_model.columns_hash[field_name.to_s]&.type)
          filter(field_name, :date)
        elsif Catalyst::Models::Filter::DEFAULT_SEARCH_FILTER_COLUMNS.include?(field_name) &&
            ar_model.columns_hash.key?(field_name.to_s)
          add_to_search_filter(field_name, existing_filters)
        end
      end

      def add_to_search_filter(field_name, existing_filters)
        search_filter = existing_filters.find { |f| f.filter_type == :search }
        if search_filter
          search_filter.db_column_name << field_name.to_sym unless search_filter.db_column_name.include?(field_name.to_sym)
        else
          filter([field_name], :search, placeholder: "Search")
        end
      end

      def form
        unless [Catalyst::Models::CustomAction, Catalyst::Models::BulkAction].any? { |klass| @current_action.is_a?(klass) }
          raise "Form block can be used only with custom action or bulk action"
        end

        form_action = @current_action
        @available_fields[form_action.name.to_sym] ||= []
        yield
      ensure
        @current_action = form_action if form_action
      end

      def define_form(dynamic, &block)
        @current_action.dynamic = Catalyst::Models::DynamicOption.validate!(dynamic)
        if dynamic
          @current_action.form_block = block
        else
          @current_action.form_block = nil
          block.call
        end
      end

      def default_filter_type(db_column_name, filter_type)
        return :multi_select if filter_type.blank? && ar_model&.defined_enums&.key?(db_column_name.to_s)

        filter_type
      end
    end
  end
end

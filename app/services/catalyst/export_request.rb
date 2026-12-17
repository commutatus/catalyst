module Catalyst
  # Resolves and authorises the parameters of an export against the model DSL, so that the client can only pick a
  # registered Catalyst model, one of its actions, an association declared by a tab and a table source method declared
  # by a dashboard table. It runs when the export is requested and again in GenerateExportFileJob, because the job
  # works from the parameters stored on the FileExport record.
  class ExportRequest
    # Raised when the parameters don't match anything the DSL declares; the request is rejected with 422.
    class InvalidRequest < ArgumentError; end

    attr_reader :model, :current_action, :action_name, :child_association, :table_source_method

    def self.authorize!(params)
      new(params).tap(&:authorize!)
    end

    def initialize(params)
      params = params.to_unsafe_h if params.respond_to?(:to_unsafe_h)
      @params = params.to_h.with_indifferent_access
    end

    def authorize!
      resolve_model!
      resolve_action!
      validate_url!
      if params[:table_source_method].present?
        authorize_table_export!
      elsif nested_export?
        authorize_nested_export!
      else
        authorize_plain_export!
      end
      self
    end

    # The page the export was requested from, kept as a link on the File Exports page. Only a same-origin path is
    # accepted, so the link can't point to another site or run a javascript: URL.
    def self.safe_path?(url)
      url = url.to_s
      return true if url.empty?

      # A backslash or control character could make a browser read "/\\evil.com" as another host.
      url.start_with?("/") && !url.start_with?("//") && !url.match?(/[\x00-\x1f\\]/)
    end

    # Shared with Exportable, which reads the export's columns from the same table, so a table that passes this check
    # is also the one whose columns are exported.
    def self.find_table(fields, source_method)
      Array(fields).flat_map { |field| widgets_in(field) }.grep(Catalyst::Models::Table)
        .find { |table| table.source_method.to_s == source_method.to_s }
    end

    def self.widgets_in(field)
      case field
      when Catalyst::Models::Row
        Array(field.sections).flat_map { |section| Array(section.widgets) } + Array(field.widgets)
      when Catalyst::Models::Section
        Array(field.widgets)
      else
        []
      end
    end
    private_class_method :widgets_in

    def ar_model = model.ar_model

    def nested_export?
      params[:associated_class_name].present? && params[:parent_id].present?
    end

    private

    attr_reader :params

    def resolve_model!
      class_name = params[:class_name].to_s
      @model = Catalyst::Model.find_by(name: class_name) if class_name.present?
      raise InvalidRequest, "#{class_name.inspect} is not a Catalyst model" if @model.blank?
    end

    def resolve_action!
      @action_name = params[:action_name].presence&.to_s || "index"
      @current_action = Catalyst::Models::Action.find_by(model, name: action_name)
      raise InvalidRequest, "#{action_name.inspect} is not an action on #{model.name}" if @current_action.blank?
    end

    def validate_url!
      raise InvalidRequest, "url must be a path on this site" unless self.class.safe_path?(params[:url])
    end

    # Index exports. associated_class_name only belongs to a tab export, which also sends parent_id; on its own it would
    # pick another model's filters and sorts. Any action other than index must also be granted, because its fields
    # decide which columns can be exported.
    def authorize_plain_export!
      if params[:associated_class_name].present?
        raise InvalidRequest, "associated_class_name needs a parent_id"
      end

      authorize_action!(ar_model, current_action.name) unless action_name == "index"
      authorize_action!(ar_model, "export")
    end

    # Dashboard tables: the source method must be the one a table on this dashboard declares.
    def authorize_table_export!
      requested = params[:table_source_method].to_s
      table = self.class.find_table(model.available_fields[current_action.name.to_sym], requested) if current_action.action_type.to_s == "dashboard"
      if table.blank? || !ar_model.respond_to?(requested)
        raise InvalidRequest, "#{requested.inspect} is not a table on #{model.name}##{action_name}"
      end

      authorize_action!(ar_model, current_action.name)
      authorize_action!(ar_model, "export")
      @table_source_method = table.source_method.to_s
    end

    # Tab exports: the association must be the one the tab declares, and a real association of the parent model.
    def authorize_nested_export!
      declared = current_action.child_records.to_s if current_action.action_type.to_s == "tab"
      reflection = ar_model.reflect_on_association(declared) if declared.present?
      if reflection.blank? || params[:child_records].to_s != declared ||
          params[:associated_class_name].to_s != reflection.klass.name
        raise InvalidRequest, "#{params[:child_records].to_s.inspect} is not a tab association on #{model.name}##{action_name}"
      end

      authorize_action!(ar_model, "export_#{current_action.name}")
      @child_association = reflection.name
    end

    def authorize_action!(record, action)
      # An action the model's policy doesn't define can't have been granted. Checked up front rather than by rescuing
      # NoMethodError, which would also hide bugs inside a host app's policy.
      policy = Catalyst::Authorization.policy(model.name, record)
      raise ::Pundit::NotAuthorizedError unless policy.respond_to?(:"#{action}?")

      Catalyst::Authorization.authorize!(model.name, record, action, missing: :deny)
    end
  end
end

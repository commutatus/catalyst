module Catalyst
  module Capabilities
    class ModelOperations < Base
      OPERATIONS = %w[list get create update].freeze

      def initialize(ct_model, operation:, source: "workflow")
        super(ct_model, source:)
        raise ArgumentError, "Unknown operation: #{operation}" unless OPERATIONS.include?(operation.to_s)

        @operation = operation.to_s
      end

      private

      def perform(args)
        send(@operation, args)
      end

      def list(args)
        Catalyst::Authorization.authorize!(@model.name, @model, :index, missing: :deny)
        records = Catalyst::Authorization.policy_scope(@model.name, :index, missing: :none)
        records = Filters.apply(records, @ct_model, args["filters"] || {})
        records = safe_order(records, args["sort_column"], args["sort_direction"] || "asc") if args["sort_column"]
        paginate(records, args)
      end

      def get(args)
        scope = Catalyst::Authorization.policy_scope(@model.name, :index, missing: :none)
        record = Catalyst::Authorization.find_record(scope, args["id"])
        Catalyst::Authorization.authorize!(@model.name, record, :show, missing: :deny)
        RecordSerializer.show(record, @ct_model)
      end

      def create(args)
        form_input = Mcp::FormInput.for_new_action(ct_model)
        set_action_context("create")
        ensure_foreign_keys_visible!(args, form_input)
        record = @model.new(form_input.attributes_for(args))
        Catalyst::Authorization.authorize!(@model.name, record, :create, missing: :deny)
        scope = Catalyst::Authorization.policy_scope(@model.name, :create, missing: :none)
        raise ActiveRecord::RecordInvalid, record unless Catalyst::Authorization.save_within_scope(record, scope)

        RecordSerializer.show(record, @ct_model)
      end

      def update(args)
        form_input = Mcp::FormInput.for_edit_action(ct_model)
        set_action_context("update")
        scope = Catalyst::Authorization.policy_scope(@model.name, :update, missing: :none)
        record = Catalyst::Authorization.find_record(scope, args["id"])
        record.assign_attributes(form_input.attributes_for(args.except("id"), record: @model.find(record.id)))
        Catalyst::Authorization.authorize!(@model.name, record, :update, missing: :deny)
        raise ActiveRecord::RecordInvalid, record unless Catalyst::Authorization.save_within_scope(record, scope)

        RecordSerializer.show(record, @ct_model)
      end

      def set_action_context(action)
        Catalyst::Current.action_type = "default-via-#{source}"
        Catalyst::Current.action_name = action
      end

      def safe_order(records, column, direction)
        return records unless @ct_model.sort_columns.map { |sort| sort.column.to_s }.include?(column.to_s)
        return records unless %w[asc desc].include?(direction.to_s.downcase)

        records.order(column => direction.to_sym)
      end

      def paginate(records, args)
        per_page = (args["per_page"] || 20).to_i.clamp(1, 100)
        page = [(args["page"] || 1).to_i, 1].max
        total_count = records.count
        total_pages = (total_count.to_f / per_page).ceil
        page_records = records.limit(per_page).offset((page - 1) * per_page)

        {
          data: page_records.map { |record| RecordSerializer.fields(record, @ct_model, :index) },
          pagination: {
            current_page: page, per_page:, total_count:, total_pages:, has_more: page < total_pages
          }
        }
      end

      def ensure_foreign_keys_visible!(args, form_input)
        assignable = form_input.assignable_names
        @model.reflect_on_all_associations(:belongs_to).each do |reflection|
          fk = reflection.foreign_key.to_s
          next if reflection.polymorphic? || args[fk].blank? || assignable.exclude?(fk)

          parent_model = ::Catalyst::Model.find_by(name: reflection.klass.name)
          raise ArgumentError, "#{reflection.klass.name} is not available to MCP tools" if parent_model.nil?

          scope = Catalyst::Authorization.policy_scope(parent_model.name, :index, missing: :none)
          parent = Catalyst::Authorization.find_record(scope, args[fk])
          Catalyst::Authorization.authorize!(parent_model.name, parent, :show, missing: :deny)
          args[fk] = parent.id
        end
      end
    end
  end
end

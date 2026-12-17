module Catalyst
  # Decides which helper method names a client may ask Catalyst to call, such as the
  # `X-CT-Helper-Method` header of `GET /requests/options` or the MCP `fetch_options` tool.
  #
  # A name is callable when it is a public method defined in the option helper modules
  # (`Catalyst::FilterOptionsHelper` and the host's `Catalyst::CustomHelper`, including named modules
  # they include) and not one Ruby or Rails mixes in. A client request also needs the name to be
  # declared as `helper_method:` on a field or filter of a model the user's role has a permission on,
  # so a user can't run option helpers that only serve models they can't open.
  module HelperMethodAllowlist
    NAME_FORMAT = /\A[a-z_][a-zA-Z0-9_]*[?!]?\z/
    DENIED_NAMES = %i[
      __send__ binding class_eval define_method eval exec fork instance_eval instance_exec
      instance_variable_get instance_variable_set method module_eval public_send send spawn syscall system
    ].to_set.freeze
    DENIED_OWNER_PREFIXES = %w[
      AbstractController:: ActionController:: ActionDispatch:: ActionView:: ActiveSupport::
    ].freeze
    DENIED_OWNERS = [::BasicObject, ::Object, ::Kernel].freeze

    module_function

    # The helper modules whose public methods may be called by name.
    def helper_modules
      [::Catalyst::FilterOptionsHelper, ::Catalyst::CustomHelper]
    end

    # Returns the method name as a Symbol when it is a callable option helper, otherwise nil.
    def resolve(name)
      name = name.to_s
      return unless NAME_FORMAT.match?(name)

      symbol = name.to_sym
      return if DENIED_NAMES.include?(symbol)

      symbol if helper_modules.any? { |mod| allowed_on?(mod, symbol) }
    end

    # Returns the method name as a Symbol when the user may call it from a request, otherwise nil.
    def resolve_for(name, user)
      symbol = resolve(name)
      symbol if symbol && accessible_declaring_model?(symbol, user)
    end

    def allowed?(name) = !resolve(name).nil?

    def allowed_on?(mod, symbol)
      return false unless mod.public_method_defined?(symbol)

      owner = mod.public_instance_method(symbol).owner
      return false if DENIED_OWNERS.include?(owner)

      # Anonymous modules have no name to check against the deny-list, so they are never trusted.
      owner_name = owner.name
      return false if owner_name.blank?

      DENIED_OWNER_PREFIXES.none? { |prefix| owner_name.start_with?(prefix) }
    end

    # True when a model that declares the helper is one the user's role has a permission on.
    def accessible_declaring_model?(symbol, user)
      model_names = declared_helpers[symbol]
      return false if model_names.blank?

      role = user.try(:ct_role)
      return false if role.blank?

      role.ct_permissions.where(ar_model_name: model_names.to_a).exists?
    end

    # { helper_method => Set of model names } for every `helper_method:` declared in the DSL.
    # The key and the hash are published in one assignment, so a concurrent request never sees one without the other.
    def declared_helpers
      models = Catalyst.config.catalyst_models
      key = models.map(&:object_id)
      cached_key, cached_helpers = @declared_helpers_cache
      return cached_helpers if cached_key == key

      build_declared_helpers(models).tap { |declared| @declared_helpers_cache = [key, declared].freeze }
    end

    def build_declared_helpers(models)
      models.each_with_object({}) do |model, declared|
        each_helper_method([model.available_fields, model.available_actions]) do |helper|
          (declared[helper.to_sym] ||= Set.new) << model.name
        end
      end.freeze
    end

    # Walks the DSL objects (fields, sections, rows, tables, filters, actions) and yields each helper_method.
    # A `Catalyst::Model` these objects point to is never followed, so a helper is only recorded under the model
    # whose DSL declares it.
    def each_helper_method(node, seen = Set.new, &block)
      case node
      when Array, Set then node.each { |child| each_helper_method(child, seen, &block) }
      when Hash then node.each_value { |child| each_helper_method(child, seen, &block) }
      when ->(object) { object.class.name.to_s.start_with?("Catalyst::Models::") }
        return unless seen.add?(node.object_id)

        helper = node.instance_variable_get(:@helper_method) if node.instance_variable_defined?(:@helper_method)
        yield helper if helper.present? && NAME_FORMAT.match?(helper.to_s)
        node.instance_variables.each { |ivar| each_helper_method(node.instance_variable_get(ivar), seen, &block) }
      end
    end
  end
end

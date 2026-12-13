module Catalyst
  # Decides which helper method names a client may ask Catalyst to call, such as the
  # `X-CT-Helper-Method` header of `GET /requests/options` or the MCP `fetch_options` tool.
  #
  # Only public methods defined in the option helper modules (`Catalyst::FilterOptionsHelper`
  # and the host's `Catalyst::CustomHelper`, including modules they include) qualify. Methods
  # Ruby or Rails mix into those modules, and reflective methods such as `send` or `eval`, never do.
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

    # Returns the method name as a Symbol when it is allowed, otherwise nil.
    def resolve(name)
      name = name.to_s
      return unless NAME_FORMAT.match?(name)

      symbol = name.to_sym
      return if DENIED_NAMES.include?(symbol)

      symbol if helper_modules.any? { |mod| allowed_on?(mod, symbol) }
    end

    def allowed?(name) = !resolve(name).nil?

    def allowed_on?(mod, symbol)
      return false unless mod.public_method_defined?(symbol)

      owner = mod.public_instance_method(symbol).owner
      return false if DENIED_OWNERS.include?(owner)

      owner_name = owner.name.to_s
      DENIED_OWNER_PREFIXES.none? { |prefix| owner_name.start_with?(prefix) }
    end
  end
end

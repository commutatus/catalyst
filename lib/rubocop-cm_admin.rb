# frozen_string_literal: true

require "rubocop"

require_relative "cm_admin/dsl_constants"
require_relative "rubocop/cop/cm_admin"
require_relative "rubocop/cm_admin/plugin"

default_config = RuboCop::ConfigLoader.load_file(
  File.expand_path("rubocop/cm_admin/config/default.yml", __dir__)
)
RuboCop::ConfigLoader.default_configuration =
  RuboCop::ConfigLoader.merge_with_default(default_config, "")

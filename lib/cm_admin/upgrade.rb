require "active_support/core_ext/enumerable"
require "active_support/core_ext/string/inflections"
require_relative "upgrade/names"
require_relative "upgrade/rewriter"
require_relative "upgrade/runner"

module CmAdmin
  # The `rails catalyst:upgrade` codemod: rewrites a host app from cm-admin names to Catalyst names.
  module Upgrade
    def self.ready?
      defined?(::Catalyst::Engine) ? true : false
    end
  end
end

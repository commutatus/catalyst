require 'zeitwerk'
require 'slim'
require 'cm_admin/version'
require 'cm_admin/engine'
require 'cm_admin/model'
require 'cm_admin/view_helpers'
require 'cm_admin/utils'
require 'cm_admin/configuration'

ActiveSupport.on_load(:active_record) do
  module ActiveRecord
    class Base
      def self.cm_admin(&block)
        # skip initialization for db migrate task.
        return if db_task_running? || assets_task_running?

        CmAdmin.initialize_model(self, &block)
      end

      def self.db_task_running?
        defined?(Rake) && Rake.methods.include?(:application) &&
          Rake.application&.top_level_tasks&.any? { |task| task.include?('db:') && task != 'db:seed' }
      end

      def self.assets_task_running?
        defined?(Rake) && Rake.methods.include?(:application) &&
          Rake.application&.top_level_tasks&.any? { |task| task.include?('assets:') }
      end
    end
  end
end

module CmAdmin
  # autoload :Model, 'cm_admin/model'
  # autoload :ViewHelpers, 'cm_admin/view_helpers'

  class Error < StandardError; end

  mattr_accessor :layout, :authorized_roles
  mattr_accessor :included_models, :cm_admin_models
  @@authorized_roles ||= []
  @@included_models ||= []
  @@cm_admin_models ||= []

  class << self
    def configure
      # instance_eval(&block)
      @config ||= Configuration.new
      yield(@config)
    end

    def layout; end

    def config
      @config ||= Configuration.new
    end

    def initialize_model(entity, &block)
      return unless entity.is_a?(Class)

      CmAdmin::Model.delete_entity(entity.name) if CmAdmin::Model.find_by({ name: entity.name })

      config.cm_admin_models << CmAdmin::Model.new(entity, &block)
    end

    def dashboards
      @dashboards ||= {}
    end

    def register_dashboard(dashboard)
      dashboards[dashboard.name.to_s.parameterize] = dashboard
    end

    def find_dashboard(name)
      dashboards[name.to_s.parameterize]
    end

    def send_email(to:, subject:, body: nil, from: nil, from_name: nil, template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil, button_link: nil, attachments: [])
      SendCmAdminEmailJob.perform_later(to:, subject:, body:, from:, from_name:, template:, partial_file_path:, partial_locals:, button_text:, button_link:, attachments:)
    end
  end
end

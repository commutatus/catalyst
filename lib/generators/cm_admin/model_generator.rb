require 'rails/generators'
require 'rails/generators/active_record'
require 'fileutils'

module CmAdmin
  module Generators
    class ModelGenerator < Rails::Generators::Base
      include Rails::Generators::Migration
      source_root File.expand_path('templates', __dir__)
      
      argument :model_name, type: :string, banner: "Model name (e.g., user)"
      
      class_option :update_existing, type: :boolean, default: false, 
                   desc: "Update existing cm_admin file instead of creating new one"
    
      class_option :trackable, type: :boolean, default: false, 
                   desc: "Add trackable to model"
      
      def self.next_migration_number(dirname)
        ActiveRecord::Generators::Base.next_migration_number(dirname)
      end
      
      def generate_cm_admin_config
        @model_class = model_name.classify
        @formatted_model_name = model_name.titleize.singularize
        @model_table = model_name.pluralize
        @app_dir = find_rails_app_dir
        @model_fields = extract_model_fields
        
        if cm_admin_file_exists? && !options.update_existing?
          say "cm_admin file already exists at #{cm_admin_file_path}. Use --update-existing to overwrite.", :yellow
          return
        end
        
        template "model_config.rb.erb", cm_admin_file_path
        add_cm_admin_to_model
        add_model_to_configuration
        add_trackable_to_model if options.trackable?
        create_trackable_migration if options.trackable?
        say "Generated cm_admin configuration for #{@model_class}", :green
      end
      
      private
      
      def add_cm_admin_to_model
        model_file_path = find_model_file
        return unless model_file_path
        
        model_content = File.read(model_file_path)
        
        if model_content.include?("include CmAdmin::#{@model_class}")
          say "CmAdmin::#{@model_class} already included in #{model_file_path}", :blue
          return
        end
        
        if model_content.match(/^\s*class\s+#{@model_class}\s*<\s*ApplicationRecord\s*$/)
          updated_content = model_content.sub(
            /^\s*class\s+#{@model_class}\s*<\s*ApplicationRecord\s*$/,
            "\\0\n  include CmAdmin::#{@model_class}"
          )
          File.write(model_file_path, updated_content)
          say "Added CmAdmin::#{@model_class} include to #{model_file_path}", :green
        else
          say "Could not find class definition in #{model_file_path}", :yellow
        end
      end
      
      def add_model_to_configuration
        config_file_path = find_config_file
        return unless config_file_path
        
        config_content = File.read(config_file_path)
        
        if config_content.include?(@model_class)
          say "#{@model_class} already in configuration", :blue
          return
        end
        
        updated_content = config_content.sub(
          /config\.included_models = \[(.*?)\]/m,
          "config.included_models = [\\1, #{@model_class}]"
        )
        
        updated_content = updated_content.gsub(/, ,/, ', ')
        updated_content = updated_content.gsub(/\[ ,/, '[')
        updated_content = updated_content.gsub(/, \]/, ']')
        
        File.write(config_file_path, updated_content)
        say "Added #{@model_class} to configuration", :green
      end
      
      def add_trackable_to_model
        model_file_path = find_model_file
        return unless model_file_path
        
        model_content = File.read(model_file_path)
        
        if model_content.include?("include Trackable")
          say "Trackable already included in #{model_file_path}", :blue
          return
        end
        
        if model_content.match(/^\s*class\s+#{@model_class}\s*<\s*ApplicationRecord\s*$/)
          updated_content = model_content.sub(
            /^\s*class\s+#{@model_class}\s*<\s*ApplicationRecord\s*$/,
            "\\0\n  include Trackable"
          )
          File.write(model_file_path, updated_content)
          say "Added Trackable include to #{model_file_path}", :green
        else
          say "Could not find class definition in #{model_file_path}", :yellow
        end
      end
      
      def create_trackable_migration
        return unless trackable_columns_needed?
        
        migration_template "add_trackable_to_model.rb.erb", "db/migrate/add_trackable_to_#{@model_table}.rb"
        say "Created migration to add trackable columns to #{@model_table}", :green
      end
      
      def trackable_columns_needed?
        begin
          schema_content = File.read(schema_file_path)
          table_definition = extract_table_definition(schema_content)
          
          return false unless table_definition
          
          !table_definition.include?('t.references :created_by') && 
          !table_definition.include?('t.belongs_to :created_by') &&
          !table_definition.include?('created_by_id') &&
          !table_definition.include?('t.references :updated_by') && 
          !table_definition.include?('t.belongs_to :updated_by') &&
          !table_definition.include?('updated_by_id')
        rescue => e
          say "Could not check trackable columns: #{e.message}", :yellow
          false
        end
      end
      
      def find_model_file
        model_path = File.join(@app_dir, 'app/models', "#{model_name}.rb")
        if File.exist?(model_path)
          model_path
        else
          say "Could not find model file at #{model_path}", :yellow
          nil
        end
      end
      
      def find_config_file
        config_path = File.join(@app_dir, 'config/initializers/zcm_admin.rb')
        if File.exist?(config_path)
          config_path
        else
          say "Could not find config file at #{config_path}", :yellow
          nil
        end
      end
      
      def find_rails_app_dir
        possible_dirs = ['.']
        
        Dir.glob('*/').each { |dir| possible_dirs << dir.chomp('/') }
        
        possible_dirs.each do |dir|
          rails_app_path = File.join(dir, 'config', 'application.rb')
          if File.exist?(rails_app_path)
            say "Found Rails application at: #{dir}", :blue
            return dir
          end
        end
        
        say "No Rails application found, using current directory", :yellow
        '.'
      end
      
      def extract_model_fields
        schema_content = File.read(schema_file_path)
        table_definition = extract_table_definition(schema_content)
        
        return [] unless table_definition
        
        parse_table_fields(table_definition)
      end
      
      def extract_table_definition(schema_content)
        pattern = /create_table\s+["']#{@model_table}["'][^}]*?do\s+\|t\|(.*?)\n\s*end/m
        match = schema_content.match(pattern)
        match ? match[1] : nil
      end
      
      def parse_table_fields(definition)
        fields = []
        definition.each_line do |line|
          next if line.strip.empty?
          
          if match = line.match(/\s*t\.(\w+)\s+["'](\w+)["'](.*)/)
            field_type = match[1]
            field_name = match[2]
            options = match[3]
            
            fields << {
              name: field_name,
              type: field_type,
              options: options.strip
            }
          end
        end
        
        fields
      end
      
      def cm_admin_file_exists?
        File.exist?(cm_admin_file_path)
      end
      
      def cm_admin_file_path
        File.join(@app_dir, 'app/models/concerns/cm_admin', "#{model_name}.rb")
      end
      
      def schema_file_path
        schema_path = File.join(@app_dir, 'db/schema.rb')
        if File.exist?(schema_path)
          schema_path
        else
          raise "Could not find schema.rb file at #{schema_path}"
        end
      end
    end
  end
end

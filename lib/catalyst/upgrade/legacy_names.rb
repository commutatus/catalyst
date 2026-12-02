require_relative "names"

module Catalyst
  module Upgrade
    # Renamed engine models keep their Catalyst names in URLs, route helpers and model_name. Class names
    # stored in the database, queued jobs and GlobalIDs are written with the new names, and old ones are
    # still read: servers on the previous release can write them during a rolling deploy, until
    # `rails catalyst:backfill_class_names` rewrites them.
    module LegacyNames
      CURRENT = Names::MODELS.merge(Names::OTHER_CONSTANTS).freeze
      LEGACY = CURRENT.invert.freeze

      module_function

      def legacy_name(class_name) = LEGACY[class_name.to_s]

      def current_name(stored_name) = CURRENT[stored_name.to_s]

      # The name kept in URLs, route helpers and model_name: the legacy short name with its Cm prefix changed to Ct.
      def kept_name(class_name)
        legacy = legacy_name(class_name)
        legacy ? legacy.sub(/\ACm/, "Ct") : class_name
      end

      def class_name(stored_name) = current_name(stored_name) || stored_name

      # A string column holding a class name: reads a stored "CmRole" as "Catalyst::Role".
      class Type < ActiveModel::Type::String
        def cast(value)
          name = super
          name && LegacyNames.class_name(name)
        end

        def deserialize(value)
          name = super
          name && LegacyNames.class_name(name)
        end
      end

      module PolymorphicNames
        def polymorphic_class_for(name)
          current = LegacyNames.current_name(name)
          current ? current.constantize : super
        end
      end

      # Form params, DOM ids and the host's translation keys (activerecord.models.ct_role) come from model_name.
      module ModelName
        def model_name
          kept = LegacyNames.kept_name(name)
          return super if kept == name

          @kept_model_name ||= ActiveModel::Name.new(self, nil, kept)
        end
      end

      module GlobalIdModelClass
        def model_class
          current = LegacyNames.current_name(model_name)
          current ? current.constantize : super
        end
      end

      module ActiveJobDeserialize
        def deserialize(job_data)
          current = LegacyNames.current_name(job_data["job_class"])
          super(current ? job_data.merge("job_class" => current) : job_data)
        end
      end

      module MailDeliveryMailer
        def perform(mailer, *, **)
          super(LegacyNames.class_name(mailer), *, **)
        end
      end
    end
  end
end

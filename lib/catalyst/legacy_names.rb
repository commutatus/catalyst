require_relative "upgrade/names"

module Catalyst
  # Renamed engine models keep their Catalyst names in URLs, route helpers and model_name. Class names
  # stored in the database, queued jobs and GlobalIDs are written with the new names, and old ones are
  # still read: servers on the previous release can write them during a rolling deploy, until
  # `rails catalyst:backfill_class_names` rewrites them.
  module LegacyNames
    CURRENT = Upgrade::Names::MODELS.merge(Upgrade::Names::OTHER_CONSTANTS).freeze
    LEGACY = CURRENT.invert.freeze

    module_function

    def legacy_name(class_name) = LEGACY[class_name.to_s]

    def current_name(stored_name) = CURRENT[stored_name.to_s]

    # The name kept in URLs, route helpers and model_name: the Catalyst one for renamed engine models.
    def kept_name(class_name) = legacy_name(class_name) || class_name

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

    # Form params, DOM ids and the host's translation keys (activerecord.models.cm_role) come from
    # model_name, so renamed engine models keep their Catalyst one.
    module ModelName
      def model_name
        legacy = LegacyNames.legacy_name(name)
        return super unless legacy

        @legacy_model_name ||= ActiveModel::Name.new(self, nil, legacy)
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

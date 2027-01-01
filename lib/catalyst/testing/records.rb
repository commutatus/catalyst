module Catalyst
  module Testing
    # Builds records with whichever of FactoryBot and Fabrication the host app uses. A broken definition raises its own error.
    module Records
      module_function

      def create(name, **attributes)
        return FactoryBot.create(name, **attributes) if factory?(name)

        ::Fabricate.create(name, attributes) if fabricator?(name)
      end

      def create_for(klass) = create(name_for(klass))

      def name_for(klass) = klass.model_name.singular_route_key.to_sym

      # The gem the app builds its records with, or nil. An app with both uses the one it has definitions for.
      def style
        styles = []
        styles << :factory_bot if defined?(FactoryBot)
        styles << :fabrication if defined?(::Fabrication)
        return :fabrication if styles.size == 2 && Rails.root.join("spec/fabricators").exist? && !Rails.root.join("spec/factories").exist?

        styles.first
      end

      # The name of a factory or fabricator that builds this class, which need not be named after it.
      def existing_name(klass)
        name = name_for(klass)
        return name if defined_for?(name)

        factory = FactoryBot.factories.to_a.find { |candidate| candidate.build_class == klass } if defined?(FactoryBot)
        factory&.name
      end

      # Creates a record and rolls it back. Returns why it could not be created, or nil.
      def creation_error(klass)
        name = existing_name(klass)
        return "has no factory or fabricator" if name.nil?

        ActiveRecord::Base.transaction(requires_new: true) do
          create(name)
          raise ActiveRecord::Rollback
        end
        nil
      rescue => e
        "#{e.class.name.demodulize}: #{e.message.lines.first.to_s.strip}"
      end

      def reload
        FactoryBot.reload if defined?(FactoryBot)
        ::Fabrication.manager.load_definitions if defined?(::Fabrication)
      end

      def defined_for?(name) = factory?(name) || fabricator?(name)

      def factory?(name)
        defined?(FactoryBot) ? FactoryBot.factories.registered?(name) : false
      end

      def fabricator?(name)
        return false unless defined?(::Fabrication)

        manager = ::Fabrication.manager
        manager.load_definitions if manager.empty?
        !manager[name].nil?
      end
    end
  end
end

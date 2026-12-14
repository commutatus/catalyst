module Catalyst
  module OmniChannel
    class ContactLinker
      class << self
        def link!(conversation)
          contact = link_for(conversation.channel, conversation.identifier)
          conversation.update!(contact: contact) if contact && conversation.contact.blank?
          if contact
            participant = conversation.ct_conversation_participants.find_by(identifier: conversation.identifier)
            participant&.update!(contact: contact)
          end
          contact
        end

        def display_name_for(contact, fallback)
          contact&.try(:cm_display_name) || contact&.try(:full_name) || contact&.try(:name) || fallback
        end

        # Ambiguous matches (2+ records) return nil — never guess.
        def link_for(channel, identifier)
          return if identifier.blank?

          config = Catalyst.config.omni_channel.contact_linking
          email = (channel.to_s == "email") ? identifier : nil
          phone = (channel.to_s == "email") ? nil : identifier

          Array(config[:models]).lazy.filter_map do |model_name|
            klass = model_name.to_s.safe_constantize
            match_in(klass, email, phone, config) if klass
          end.first
        end

        private

        def match_in(klass, email, phone, config)
          value = email || phone
          scopes = (email ? Array(config[:email_fields]) : Array(config[:phone_fields])).filter_map do |field|
            field = field.to_s
            if field.include?(".")
              association_scope(klass, field, value)
            elsif klass.column_names.include?(field)
              klass.where(field => value)
            end
          end
          return if scopes.empty?

          records = scopes.reduce { |combined, scope| combined.or(scope) }.limit(2).to_a
          (records.size == 1) ? records.first : nil
        end

        def association_scope(klass, field, value)
          assoc_name, column = field.split(".", 2)
          reflection = klass.reflect_on_association(assoc_name)
          return unless reflection&.macro == :has_many

          klass.joins(assoc_name.to_sym).where(reflection.klass.table_name => {column => value})
        end
      end
    end
  end
end

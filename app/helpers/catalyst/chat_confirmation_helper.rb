module Catalyst
  module ChatConfirmationHelper
    def chat_confirmation_details(call)
      model = Catalyst::Mcp::Registry.mcp_models.sort_by { |item| -item.mcp_name.length }
        .find { |item| call["name"].start_with?("#{item.mcp_name}_") }
      return {heading: call["name"].titleize, fields: []} unless model

      action_name = call["name"].delete_prefix("#{model.mcp_name}_")
      form_action = {"create" => :new, "update" => :edit}.fetch(action_name, action_name.to_sym)
      action = Catalyst::Models::Action.find_by(model, name: form_action.to_s)
      form = case form_action
      when :new then Catalyst::Mcp::FormInput.for_new_action(model)
      when :edit then Catalyst::Mcp::FormInput.for_edit_action(model)
      else Catalyst::Mcp::FormInput.for_action_fields(model, form_action)
      end
      args = call["arguments"] || {}
      record = model.ar_model.new
      assignable = args.slice(*model.ar_model.attribute_names).except(model.ar_model.primary_key)
      record.assign_attributes(assignable)
      heading = case action_name
      when "create" then "Create #{model.formatted_name}"
      when "update" then "Update #{model.formatted_name}"
      else action&.formatted_name || action_name.delete_prefix("bulk_").titleize
      end
      heading += " for #{args["record_ids"].size} #{model.formatted_name.pluralize}" if args["record_ids"].is_a?(Array)
      fields = args.map do |key, value|
        field = form.entries.find { |entry| entry.name == key }&.field
        label = field&.label.presence || key.delete_suffix("_ids").delete_suffix("_id").titleize
        label = model.formatted_name.pluralize if key == "record_ids"
        label = label.to_s.sub(/\s+Ids?\z/i, "")
        label = label.pluralize if key.end_with?("_ids") && key != "record_ids"
        [label, chat_confirmation_value(model, record, key, value, field)]
      end
      {heading:, fields:}
    end

    def chat_confirmation_value(model, record, key, value, field)
      return "—" if value.nil?

      reflection = model.ar_model.reflect_on_all_associations.find do |association|
        (!association.polymorphic? && association.foreign_key.to_s == key && association.macro == :belongs_to) ||
          (!association.polymorphic? && "#{association.name.to_s.singularize}_ids" == key)
      end
      return chat_confirmation_records(model.ar_model, value) if key.in?(%w[id record_ids])
      return chat_confirmation_records(reflection.klass, value) if reflection

      display_field = %i[index show].flat_map { |name| Catalyst::Mcp::ToolSchema.action_fields(model, name) }
        .find { |item| item.field_name.to_s == key }
      display_type = display_field&.field_type
      if display_type.in?(%i[badge enum date datetime])
        return show_field_value(record, display_field)
      end
      input_type = field&.input_type
      if input_type.in?(%i[date datetime]) && value.present?
        return Date.parse(value.to_s).strftime(Catalyst.config.display_date_format) if input_type == :date

        return Time.zone.parse(value.to_s).in_time_zone(user_time_zone).strftime(Catalyst.config.display_datetime_format)
      end
      if model.ar_model.defined_enums.key?(key)
        return value.to_s.titleize
      end
      if field&.collection.is_a?(Array) || field&.collection.is_a?(Hash)
        options = field.collection.to_a
        labels = Array(value).map do |selected|
          option = options.find { |item| item.is_a?(Array) && item.last.to_s == selected.to_s }
          option ? option.first : selected.to_s.titleize
        end
        return labels.join(", ")
      end
      return safe_join(value.map { |name, item| content_tag(:div, safe_join([content_tag(:strong, name.to_s.titleize), ": ", chat_confirmation_value(model, record, name, item, nil)])) }) if value.is_a?(Hash)
      return safe_join(value.map { |item| chat_confirmation_value(model, record, key, item, nil) }, tag.br) if value.is_a?(Array)

      value
    rescue ArgumentError
      "Unavailable"
    end

    def user_time_zone
      (::Current.user.try(:time_zone).presence || ::Current.user.try(:timezone).presence || Time.zone.name).presence
    end

    def chat_confirmation_records(klass, ids)
      model = Catalyst::Model.find_by(name: klass.name)
      return "Unavailable record" unless model

      Catalyst::Authorization.load_permissions if Catalyst::Current.user_permissions.nil?
      return "Unavailable record" unless Catalyst::Authorization.allowed?(model.name, klass, :show, missing: :deny)

      scope = Catalyst::Authorization.policy_scope(model.name, :show, nil, missing: :none)
      safe_join(Array(ids).map do |id|
        record = scope.find_by(klass.primary_key => id)
        next "Unavailable record" unless record

        title_key = Catalyst::Models::Action.find_by(model, name: "show")&.page_title
        title = title_key.is_a?(Symbol) ? record.public_send(title_key) : record.try(:ct_display_name) || record.try(:name)
        friendly_id = record.try(:formatted_id).presence || record.try(:friendly_id).presence
        label = [friendly_id, title].compact_blank.uniq.join(" | ").presence || model.formatted_name
        url = Catalyst.record_url_for(record)
        url.present? ? link_to(label, url, target: "_blank", rel: "noopener") : label
      end, tag.br)
    end
  end
end

require "catalyst/testing/form_fields"

module Catalyst
  module Testing
    # Checks that the options of a remote select (fetch_config) can be found by typing the label they show.
    class OptionSearch
      UNMATCHED_SEARCH = "zzqxjunmatched".freeze
      WORD_EDGES = /\A[^\p{L}\p{N}]+|[^\p{L}\p{N}]+\z/

      Select = Struct.new(:ct_model, :action_name, :field, :name, :nested_in) do
        def filter? = field.is_a?(Catalyst::Models::Filter)

        def action_id = "#{ct_model.name}##{action_name}"

        def id = "#{action_id} #{filter? ? "filter" : "form_field"} :#{[nested_in, name].compact.join(".")}"

        def matches?(patterns)
          Array(patterns).any? { |pattern| [id, action_id, ct_model.name].any? { |value| pattern === value } }
        end

        def raw_config = field.instance_variable_get(:@fetch_config)
      end

      class << self
        # The new and edit forms usually share their fields, so a select declared the same way twice is listed once.
        def selects_for(ct_model)
          selects = ct_model.available_actions.flat_map { |action| filters(ct_model, action) + form_fields(ct_model, action) }
          selects.select(&:raw_config).uniq { |select| [select.filter?, select.nested_in, select.name, select.raw_config] }
        end

        private

        def filters(ct_model, action)
          Array(action.filters).compact.map { |filter| Select.new(ct_model, action.name, filter, filter.db_column_name) }
        end

        def form_fields(ct_model, action)
          FormFields.for(ct_model, action.name).map { |entry| Select.new(ct_model, action.name, entry.field, entry.name, entry.nested_in) }
        end
      end

      # The block builds a record of the class it is given, for a select that lists nothing yet.
      def initialize(select, record, user:, &build_option)
        @select = select
        @record = record
        @owner = select.nested_in ? nested_record : record
        @build_option = build_option
        @config = select.filter? ? select.field.fetch_config(user) : select.field.fetch_config(@owner)&.with_object(@owner)
      end

      # What is wrong with the select, or nil. A lambda fetch_config may return nil, which leaves nothing to search.
      def problem
        return if @config.nil?

        option = first_option
        return "lists no options to check: have the #{@record.class.name} factory build what its scope needs, or leave it out with skip:" if option.nil?

        label, value = @config.option_pairs([option]).first
        return "shows an option with a blank label (#{@config.model}##{@config.title_method})" if label.blank?
        return "still lists #{label.inspect} after typing text that matches nothing, so its search is not applied" if found?(value, UNMATCHED_SEARCH)

        missing = words(label).reject { |word| found?(value, word) }
        "shows #{label.inspect}, but typing #{missing.map(&:inspect).join(" or ")} does not find it" if missing.any?
      end

      private

      def first_option
        listed("").first || begin
          @build_option&.call(@config.model.constantize)
          listed("").first
        end
      end

      def listed(search) = @config.fetch_results(search:, params: dependent_params).last

      # The endpoint returns ten options a page; the one being looked for may be on a later page.
      def found?(value, search)
        results = listed(search)
        results = results.except(:limit, :offset) if results.is_a?(ActiveRecord::Relation)
        @config.option_pairs(results).any? { |_label, listed_value| listed_value == value }
      end

      def words(label) = label.to_s.split(/\s+/).map { |word| word.gsub(WORD_EDGES, "") }.compact_blank.uniq

      def dependent_params
        @dependent_params ||= @config.dependent_fields.index_with do |field|
          source = field.start_with?("parent.") ? @record : @owner
          name = field.split(".").last
          source.public_send(name) if source.respond_to?(name)
        end
      end

      def nested_record
        reflection = @record.class.reflect_on_association(@select.nested_in)
        return @record if reflection.nil?

        Array(@record.public_send(reflection.name)).first || reflection.klass.new
      end
    end
  end
end

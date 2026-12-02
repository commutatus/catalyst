require "rspec/expectations"

module Catalyst
  module Testing
    module Matchers
      extend RSpec::Matchers::DSL

      matcher :list_records do |*records|
        expected = records.flatten

        match do |page|
          @actual_ids = page.record_ids
          @expected_ids = expected.map { |record| page.record_id(record) }
          @in_order ? @actual_ids == @expected_ids : @actual_ids.sort == @expected_ids.sort
        end

        match_when_negated do |page|
          raise ArgumentError, "list_records(...).in_order cannot be negated: assert the order you expect instead" if @in_order

          @actual_ids = page.record_ids
          @expected_ids = expected.map { |record| page.record_id(record) }
          (@actual_ids & @expected_ids).empty?
        end

        chain(:in_order) { @in_order = true }

        failure_message do |page|
          lines = ["expected the #{page.listed_model.name} list to show exactly #{ids(@expected_ids)}#{" in that order" if @in_order}",
            "         but it showed #{ids(@actual_ids)}"]
          missing = @expected_ids - @actual_ids
          extra = @actual_ids - @expected_ids
          lines << "missing: #{ids(missing)}" if missing.any?
          lines << "unexpected: #{ids(extra)}" if extra.any?
          lines.join("\n")
        end

        failure_message_when_negated do |page|
          "expected the #{page.listed_model.name} list not to show #{ids(@expected_ids)}, but it showed #{ids(@actual_ids & @expected_ids)}"
        end

        description { "list exactly #{expected.size} record(s)#{" in order" if @in_order}" }

        define_method(:ids) { |list| list.empty? ? "no records" : "records #{list.join(", ")}" }
      end

      matcher :include_records do |*records|
        expected = records.flatten

        match do |page|
          @actual_ids = page.record_ids
          @expected_ids = expected.map { |record| page.record_id(record) }
          @in_order ? (@actual_ids & @expected_ids) == @expected_ids : (@expected_ids - @actual_ids).empty?
        end

        chain(:in_order) { @in_order = true }

        failure_message do |page|
          lines = ["expected the #{page.listed_model.name} list to include #{ids(@expected_ids)}#{" in that order" if @in_order}",
            "          but it showed #{ids(@actual_ids)}"]
          missing = @expected_ids - @actual_ids
          lines << "missing: #{ids(missing)}" if missing.any?
          lines.join("\n")
        end

        failure_message_when_negated do |page|
          "expected the #{page.listed_model.name} list not to include all of #{ids(@expected_ids)}, but it showed #{ids(@actual_ids)}. " \
            "To assert that none of them is listed, use `not_to list_records`."
        end

        description { "include #{expected.size} record(s)#{" in order" if @in_order}" }

        define_method(:ids) { |list| list.empty? ? "no records" : "records #{list.join(", ")}" }
      end

      matcher :list_count do |expected|
        match { |page| (@counted = page.total_count) == expected }

        failure_message { |page| "expected the #{page.listed_model.name} list to count #{expected} record(s), but it counted #{@counted}" }

        failure_message_when_negated { |page| "expected the #{page.listed_model.name} list not to count #{expected} record(s)" }
      end

      matcher :have_column do |name|
        match do |page|
          column = page.declared_column!(name)
          @shown = @hidden ? page.hidden_column_names : page.visible_column_names
          next false unless @shown.include?(column)
          next true unless @with_value

          @actual_text = page.cell_text(@record, column)
          @text.is_a?(Regexp) ? @text.match?(@actual_text.to_s) : @actual_text == @text.to_s
        end

        chain(:hidden) { @hidden = true }

        chain(:with_value) do |record, text|
          @with_value = true
          @record = record
          @text = text
        end

        failure_message do |page|
          kind = @hidden ? "hidden column" : "column"
          next "expected the #{page.listed_model.name} list to have #{kind} :#{name}, but it has #{@shown.map { |column| ":#{column}" }.join(", ").presence || "none"}" unless @shown.include?(name.to_s)
          next "expected #{kind} :#{name} to show #{@text.inspect} for record #{page.record_id(@record)}, but that record is not listed" if @actual_text.nil?

          "expected #{kind} :#{name} to show #{@text.inspect} for record #{page.record_id(@record)}, but it shows #{@actual_text.inspect}"
        end

        failure_message_when_negated do |page|
          "expected the #{page.listed_model.name} list not to have #{@hidden ? "hidden column" : "column"} :#{name}#{" showing #{@text.inspect}" if @with_value}"
        end
      end
    end
  end
end

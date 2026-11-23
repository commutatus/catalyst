require "rspec/expectations"

module Catalyst
  module Testing
    module Matchers
      extend RSpec::Matchers::DSL

      # expect(catalyst_show(invoice)).to have_field(:status).with_value("Paid")
      matcher :have_field do |name|
        match do |page|
          field = page.declared_field!(name)
          next false unless page.field_names.include?(field)
          next true unless @with_value

          @actual_text = page.field_text(field)
          @text.is_a?(Regexp) ? @text.match?(@actual_text.to_s) : @actual_text == @text.to_s
        end

        chain(:with_value) do |text|
          @with_value = true
          @text = text
        end

        failure_message do |page|
          subject = "the #{page.cm_model.name} #{page.action_name} page"
          unless page.field_names.include?(name.to_s)
            shown = page.field_names.map { |field| ":#{field}" }.join(", ").presence || "no fields"
            next "expected #{subject} to show field :#{name}, but it shows #{shown}"
          end

          "expected field :#{name} on #{subject} to show #{@text.inspect}, but it shows #{@actual_text.inspect}"
        end

        failure_message_when_negated do |page|
          "expected the #{page.cm_model.name} #{page.action_name} page not to show field :#{name}#{" as #{@text.inspect}" if @with_value}, but it does"
        end
      end

      # expect(catalyst_show(invoice)).to have_tab(:payments)
      matcher :have_tab do |name|
        match { |page| page.tab_names.include?(page.declared_tab!(name)) }

        failure_message do |page|
          tabs = page.tab_names.map { |tab| ":#{tab}" }.join(", ").presence || "no tabs"
          "expected the #{page.cm_model.name} page to have tab :#{name}, but it has #{tabs}"
        end

        failure_message_when_negated { |page| "expected the #{page.cm_model.name} page not to have tab :#{name}, but it does" }
      end
    end
  end
end

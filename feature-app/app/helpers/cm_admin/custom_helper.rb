module CmAdmin
  module CustomHelper
    def select_options_for_cm_role(_ = nil, _ = nil)
      ::CmRole.pluck(:name, :id)
    end

    def select_options_for_category(_ = nil, _ = nil)
      ::Article.categories.keys.map { |category| [category.humanize, category] }
    end

    def select_options_for_tags(_ = nil, _ = nil)
      ::Article.tags.keys.map { |tag| [tag.titleize, tag] }
    end

    def yes_no_option(field, value)
      [
        ['Yes', true],
        ['No', false]
      ]
    end

    def yes_no_radio_options(field, value)
      [
        ['Yes', 'yes'],
        ['No', 'no']
      ]
    end


  end
end

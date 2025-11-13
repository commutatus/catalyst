module PaperTrailDefaultConfig
  def has_paper_trail(options = {})
    # Add PaperTrail ignoreable fields
    options[:ignore] = Array(options[:ignore]) | %i[created_at updated_at]
    super(options)
  end
end

# Extend ActiveRecord base so all models can inherit it
ActiveSupport.on_load(:active_record) do
  ActiveRecord::Base.singleton_class.prepend(PaperTrailDefaultConfig)
end

module PaperTrailDefaultConfig
  def has_paper_trail(options = {})
    super(options.merge(ignore: Array(options[:ignore]) | %i[created_at updated_at]))
  end
end

ActiveSupport.on_load(:active_record) do
  ActiveRecord::Base.singleton_class.prepend(PaperTrailDefaultConfig)
end

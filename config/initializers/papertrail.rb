module PaperTrailDefaultConfig
  # rubocop:disable Naming/PredicatePrefix
  def has_paper_trail(options = {})
    super(options.merge(ignore: Array(options[:ignore]) | %i[created_at updated_at]))
  end
  # rubocop:enable Naming/PredicatePrefix
end

ActiveSupport.on_load(:active_record) do
  ActiveRecord::Base.singleton_class.prepend(PaperTrailDefaultConfig)
end

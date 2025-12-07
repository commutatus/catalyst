class ModelSummaryService
  def initialize(model_class, scope = nil)
    @model = model_class
    @scope = scope || model_class.all
  end

  def summary
    return {} unless @model < ActiveRecord::Base

    {
      model: @model.name,
      total_records: total_records,
      new_today: new_today,
      new_this_week: new_this_week,
      new_this_month: new_this_month,
      recent_changes: recent_changes,
      last_created: last_created,
      status_columns: status_columns,
      columns_summary: column_based_summary
    }
  end

  private

  def total_records
    @scope.count
  end

  def new_today
    @scope.where(created_at: Time.zone.today.all_day).count if @model.column_names.include?("created_at")
  end

  def new_this_week
    return unless @model.column_names.include?("created_at")

    @scope.where(created_at: 7.days.ago.beginning_of_day..Time.zone.now).count
  end

  def new_this_month
    return unless @model.column_names.include?("created_at")

    @scope.where(created_at: 30.days.ago.beginning_of_day..Time.zone.now).count
  end

  def recent_changes
    return unless @model.column_names.include?("updated_at")

    @scope.order(updated_at: :desc).limit(5).pluck(:id, :updated_at)
  end

  def last_created
    return unless @model.column_names.include?("created_at")

    @scope.order(created_at: :desc).limit(1).pluck(:id, :created_at).first
  end

  def status_columns
    status_summary = {}
    @model.columns.each do |col|
      status_summary[col.name] = @scope.group(col.name).count if col.name.end_with?("status")
    end

    status_summary
  end

  def column_based_summary
    summary = {}

    # Count distinct values for each string/enum-like column
    @model.columns.each do |col|
      next unless %i[string integer boolean].include?(col.type)
      next if col.name.ends_with?("_id") || col.name.end_with?("status")

      begin
        summary[col.name] = @scope.group(col.name).count
      rescue StandardError
        next
      end
    end

    summary
  end
end

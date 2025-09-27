class ModelSummaryService
    def initialize(model_class)
      @model = model_class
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
      @model.count
    end
  
    def new_today
      @model.where(created_at: Time.zone.today.all_day).count if @model.column_names.include?("created_at")
    end
  
    def new_this_week
      if @model.column_names.include?("created_at")
        @model.where(created_at: 7.days.ago.beginning_of_day..Time.zone.now).count
      end
    end

    def new_this_month
      if @model.column_names.include?("created_at")
        @model.where(created_at: 30.days.ago.beginning_of_day..Time.zone.now).count
      end
    end
  
    def recent_changes
      if @model.column_names.include?("updated_at")
        @model.order(updated_at: :desc).limit(5).pluck(:id, :updated_at)
      end
    end
  
    def last_created
      if @model.column_names.include?("created_at")
        @model.order(created_at: :desc).limit(1).pluck(:id, :created_at).first
      end
    end

    def status_columns
      status_summary = {}
      @model.columns.each do |col|
        if col.name.end_with?("status")
          status_summary[col.name] = @model.group(col.name).count
        end
      end

      status_summary
    end
  
    def column_based_summary
      summary = {}
  
      # Count distinct values for each string/enum-like column
      @model.columns.each do |col|
        next unless [:string, :integer, :boolean].include?(col.type)
        next if col.name.ends_with?("_id") || col.name.end_with?("status")
  
        begin
          summary[col.name] = @model.group(col.name).count
        rescue
          next
        end
      end
  
      summary
    end
  end
  
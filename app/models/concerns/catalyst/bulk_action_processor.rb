module Catalyst
  class BulkActionProcessor
    extend ActiveSupport::Concern

    attr_accessor :invalid_records, :success_records

    def initialize(current_action, model, params)
      @invalid_records = []
      @success_records = []
      @current_action = current_action
      @model = model
      @params = params
    end

    def perform_individual_action
      @params[:selected_ids].split(",").each do |id|
        ar_object = @model.ar_model.find(id)
        column_name = @model.available_fields[:index].first.field_name
        begin
          @current_action.code_block.call(id)
          @error_message = nil
          @formatted_error_message = nil
        rescue => e
          @error_message = e.message
          record_identifier = ERB::Util.html_escape(ar_object.send(column_name).to_s)
          @formatted_error_message =
            case e
            when NoMethodError, NameError
              "#{record_identifier} - #{ERB::Util.html_escape(e.message.slice(0..(e.message.index(" for") || -1)))}"
            when ActiveRecord::RecordInvalid
              "#{record_identifier} - #{ERB::Util.html_escape(e.record.errors.full_messages.join(", "))}"
            else
              "#{record_identifier} - #{ERB::Util.html_escape(e.message)}"
            end
        end
        if @error_message
          @invalid_records << OpenStruct.new({row_identifier: ar_object.send(column_name), formatted_error_message: @formatted_error_message,
                                               error_message: @error_message, failed_id: ar_object.id})
        end
        @success_records << OpenStruct.new({row_identifier: ar_object.send(column_name)}) unless @error_message
      end
      self
    end

    def perform_bulk_action
      ar_object = @model.ar_model.where(id: @params[:selected_ids].split(","))
      column_name = @model.available_fields[:index].first.field_name
      begin
        @current_action.code_block.call(@params[:selected_ids].split(","))
        @error_message = nil
      rescue => e
        @formatted_error_message = ERB::Util.html_escape(e.message)
        @error_message = e.message
      end
      if @error_message
        @invalid_records << OpenStruct.new({row_identifier: ar_object.map(&column_name), formatted_error_message: @formatted_error_message,
                                             error_message: @error_message, failed_id: @params[:selected_ids].split(",")})
      end
      self
    end
  end
end

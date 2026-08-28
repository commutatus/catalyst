class AddDeliveryChannelToOtpRequests < ActiveRecord::Migration[7.0]
  def change
    add_column :otp_requests, :delivery_channel, :integer unless column_exists?(:otp_requests, :delivery_channel) # enum: email=0, phone=1
  end
end

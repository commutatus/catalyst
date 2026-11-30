class AddEmailToOtpRequests < ActiveRecord::Migration[8.0]
  def change
    add_column :otp_requests, :email, :citext unless column_exists?(:otp_requests, :email)
    add_index :otp_requests, :email unless index_exists?(:otp_requests, :email)
    change_column_null :otp_requests, :user_id, true
  end
end

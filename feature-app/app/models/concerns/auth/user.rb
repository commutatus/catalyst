module Auth
  module User
    extend ActiveSupport::Concern

    included do
      extend Devise::Models

      # Include default devise modules. Others available are:
      # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
      devise :database_authenticatable, :registerable,
             :recoverable, :rememberable, :validatable, :cm_admin_authenticatable

      before_save :assign_random_password, if: -> { encrypted_password.blank? && password.blank? }

      # The Following is required for access_token creation
      def generate_token(type: 'access')
        exp = type == 'access' ? (Time.now + 2.hours).to_i : (Time.now + 6.month).to_i
        payload = { user_id: id, iat: Time.now.to_i, exp: }
        secret_token = Rails.application.credentials.dig(:auth, :"#{type}_token_secret")
        token = JWT.encode(payload, secret_token)
        api_tokens.create!(token:, token_type: type, expires_at: Time.zone.at(exp))
        token
      end

      def create_otp_request(status = :cancelled)
        otp = rand(100_000..999_999)
        otp_request = otp_requests.new(otp:, status: :created)
        if otp_request.save
          otp_requests.where.not(id: otp_request.id).timed_out.update_all(status: :time_out, expired_at: DateTime.now)
          otp_requests.where.not(id: otp_request.id).active.update_all(status:, expired_at: DateTime.now)
        end
        otp_request
      end

      def verify_otp?(otp)
        otp_requests.timed_out.update_all(status: :time_out, expired_at: DateTime.now)
        active_otp = otp_requests.active.last
        return false unless active_otp.present? && active_otp.otp.to_s == otp

        active_otp.update!(status: :verified, verified_at: DateTime.now)
        otp_requests.active.update_all(status: :cancelled, expired_at: DateTime.now) if otp_requests.active.present?
        true
      end

      def can_access_admin_panel?
        true
      end

      def remember_me?
        true
      end

      protected

      def password_match?
        false
      end

      def password_required?
        false
      end

      def assign_random_password
        generated_password = Devise.friendly_token.first(12)
        self.password = generated_password
        self.password_confirmation = generated_password
      end

      private

      def password_match
        errors.add(:base, 'Passwords do not match') unless password == password_confirmation
      end

      def password_complexity
        errors.add(:password, "must contain at least one lowercase letter") unless password =~ /[a-z]/
        errors.add(:password, "must contain at least one uppercase letter") unless password =~ /[A-Z]/
        errors.add(:password, "must contain at least one digit") unless password =~ /\d/
        errors.add(:password, "must contain at least one special character") unless password =~ /[^A-Za-z0-9]/
      end
    end
  end
end

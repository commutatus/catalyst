module Auth
  module User
    extend ActiveSupport::Concern

    included do
      extend Devise::Models
      include OtpAuthenticatable

      # Include default devise modules. Others available are:
      # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
      devise :database_authenticatable, :registerable,
        :recoverable, :rememberable, :validatable, :catalyst_authenticatable

      before_save :assign_random_password, if: -> { encrypted_password.blank? && password.blank? }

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
        errors.add(:base, "Passwords do not match") unless password == password_confirmation
      end

      def password_complexity
        errors.add(:password, "must contain at least one lowercase letter") unless /[a-z]/.match?(password)
        errors.add(:password, "must contain at least one uppercase letter") unless /[A-Z]/.match?(password)
        errors.add(:password, "must contain at least one digit") unless /\d/.match?(password)
        errors.add(:password, "must contain at least one special character") unless /[^A-Za-z0-9]/.match?(password)
      end
    end
  end
end

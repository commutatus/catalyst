class EmailValidator < ActiveModel::EachValidator
  def validate_each(record, attribute, value)
    record.errors.add(attribute, :invalid) unless URI::MailTo::EMAIL_REGEXP.match?(value.to_s)
  end
end

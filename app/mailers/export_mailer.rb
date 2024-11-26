class ExportMailer < ApplicationMailer
  def export_file(to, model, link, expires_at)
    @model = model
    @link = link
    @expires_at = expires_at.utc
    mail(to:, subject: "#{@model} Export is ready for download")
  end
end

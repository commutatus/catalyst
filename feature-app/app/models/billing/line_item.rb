module Billing
  class LineItem < ApplicationRecord
    include Catalyst::Admin::Billing::LineItem

    belongs_to :invoice

    validates :description, presence: true

    delegate :number, to: :invoice, prefix: true
  end
end

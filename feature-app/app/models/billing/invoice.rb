module Billing
  class Invoice < ApplicationRecord
    has_paper_trail

    include Catalyst::Admin::Billing::Invoice

    enum :status, {draft: 0, sent: 1, paid: 2}

    has_many :line_items, dependent: :destroy

    validates :number, presence: true, uniqueness: true
  end
end

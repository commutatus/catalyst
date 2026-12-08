FactoryBot.define do
  factory :billing_invoice, class: "Billing::Invoice" do
    sequence(:number) { |n| "INV-#{1000 + n}" }
    customer_name { Faker::Company.name }
    amount { 1250.50 }
    issued_on { Date.new(2026, 11, 1) }
  end

  factory :billing_line_item, class: "Billing::LineItem" do
    invoice factory: :billing_invoice
    description { "Consulting" }
    quantity { 3 }
  end
end

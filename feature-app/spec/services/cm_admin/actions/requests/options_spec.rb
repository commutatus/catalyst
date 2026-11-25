require "rails_helper"

RSpec.describe Catalyst::Actions::Requests::Options do
  let(:params) { ActionController::Parameters.new(parent_field: "country_id", parent_value: "1") }

  def call(controller:, headers: {"X-CM-Helper-Method" => "tenant_options"})
    request = instance_double(ActionDispatch::Request, headers:)
    allow(controller).to receive(:request).and_return(request)
    described_class.new(action: nil, ar_model: nil, params:, controller:).call
  end

  it "renders options from a view context helper" do
    controller = Catalyst::RequestsController.new
    view_context = Object.new
    view_context.define_singleton_method(:tenant_options) { |parent_field, parent_value| [{value: parent_value}] }
    allow(controller).to receive(:view_context).and_return(view_context)

    result = call(controller:)

    expect(result.formats[:json][:json]).to eq([{value: "1"}])
  end

  it "falls back to a private controller method" do
    controller_class = Class.new(Catalyst::RequestsController) do
      private

      def tenant_options(parent_field, parent_value)
        [{tenant: parent_value}]
      end
    end
    controller = controller_class.new
    allow(controller).to receive(:view_context).and_return(Object.new)

    result = call(controller:)

    expect(result.formats[:json][:json]).to eq([{tenant: "1"}])
  end

  it "returns an empty array and warns for an unknown helper" do
    controller = Catalyst::RequestsController.new
    allow(controller).to receive(:view_context).and_return(Object.new)
    allow(Rails.logger).to receive(:warn)

    result = call(controller:, headers: {"X-CM-Helper-Method" => "missing_helper"})

    expect(result.formats[:json][:json]).to eq([])
    expect(Rails.logger).to have_received(:warn).with("Helper method not found: missing_helper")
  end

  it "returns an empty array without the header" do
    controller = Catalyst::RequestsController.new
    allow(controller).to receive(:view_context).and_return(Object.new)

    result = call(controller:, headers: {})

    expect(result.formats[:json][:json]).to eq([])
  end
end

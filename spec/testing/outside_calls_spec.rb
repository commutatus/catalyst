require "rails_helper"

RSpec.describe Catalyst::Testing::OutsideCalls do
  it "lets local connections through, and stops blocking afterwards" do
    server = TCPServer.new("127.0.0.1", 0)

    expect(described_class.block { TCPSocket.new("127.0.0.1", server.addr[1]).close }).to be_empty
    expect { described_class.check!("payments.example.com") }.not_to raise_error
  ensure
    server&.close
  end
end

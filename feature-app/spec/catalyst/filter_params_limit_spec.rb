require "rails_helper"

RSpec.describe "Filter params limits" do
  let(:too_large_error) { Catalyst::Utils::FilterParamsTooLargeError }

  def decode(value, **) = Catalyst::Utils.decode_filter_params(value, **)

  it "decodes filters within the limits" do
    filters = {"search" => "João", "multi_select" => {"user_id" => Array.new(200) { SecureRandom.uuid }}}

    expect(decode(Catalyst::Utils.encode_filter_params(filters), raise_if_too_large: true)).to eq(filters)
  end

  it "still decodes plain and uncompressed JSON" do
    expect(decode('{"search":"a"}')).to eq("search" => "a")
    expect(decode(Base64.urlsafe_encode64('{"search":"a"}', padding: false))).to eq("search" => "a")
  end

  it "ignores a truncated value" do
    expect(decode(Catalyst::Utils.encode_filter_params({search: "abcdefgh"})[0..-12])).to eq({})
  end

  {
    "filters that are too large once decompressed" => -> { Catalyst::Utils.encode_filter_params({search: "a" * 200.kilobytes}) },
    "encoded values that are too long" => -> { Catalyst::Utils.encode_filter_params({search: SecureRandom.alphanumeric(40.kilobytes)}) },
    "plain JSON that is too long" => -> { {search: "a" * 20.kilobytes}.to_json }
  }.each do |description, value|
    it "ignores or raises on #{description}" do
      expect(decode(value.call)).to eq({})
      expect { decode(value.call, raise_if_too_large: true) }.to raise_error(too_large_error)
    end
  end

  it "stops decompressing at the limit" do
    encoded = Base64.urlsafe_encode64(Zlib::Deflate.deflate("a" * 5.megabytes), padding: false)
    inflated = 0
    allow_any_instance_of(Zlib::Inflate).to receive(:inflate).and_wrap_original do |original, raw, &block|
      original.call(raw) do |chunk|
        inflated += chunk.bytesize
        block.call(chunk)
      end
    end

    expect(encoded.bytesize).to be < Catalyst::Utils::MAX_ENCODED_FILTER_PARAMS_SIZE
    expect(decode(encoded)).to eq({})
    expect(inflated).to be < 200.kilobytes
  end
end

require "active_support/core_ext/numeric/bytes"

module Catalyst::Utils
  # Longer than any URL Puma accepts, so only filters sent in a request body can reach it.
  MAX_ENCODED_FILTER_PARAMS_SIZE = 16.kilobytes
  MAX_FILTER_PARAMS_SIZE = 100.kilobytes

  class FilterParamsTooLargeError < StandardError
    def initialize(message = "The filters are too large") = super
  end

  class << self
    def serialize_csv_columns(*columns, **hashes)
      # Turns an arbitrary list of args and kwargs into a list of params to be used in a form
      # For example, turns Catalyst::Utils.serialize_csv_columns(:a, :b, c: [:d, e: :h], f: :g)
      # into [:a, :b, "c/d", "c/e/h", "f/g"]
      columns.map(&:to_s) + hashes.map do |key, value|
        serialize_csv_columns(*value).map do |column|
          "#{key}/#{column}"
        end
      end.reduce([], :+)
    end

    def deserialize_csv_columns(list, method)
      # Does the opposite operation of serialize_csv_columns
      list.reduce(recursive_hash) do |acc, item|
        tokens = item.to_s.split("/")
        send(method, acc, tokens.shift, tokens)
      end
    end

    def recursive_hash
      func = ->(h, k) { h[k] = Hash.new(&func) }
      # This hash creates a new hash, infinitely deep, whenever a value is not found
      # recursive_hash[:a][:b][:c][:d] will never fail
      Hash.new(&func)
    end

    def as_json_params(hash, key, tokens)
      hash.empty? && hash = {only: [], methods: [], include: recursive_hash}
      if tokens.empty?
        # base case
        hash[:methods] << key
      else
        # recursive case
        # hash[:associations] ||= {}
        hash[:include][key] = as_json_params(hash[:include][key], tokens.shift, tokens)
      end
      hash
    end

    # Encodes filter params as zlib-compressed, base64url-encoded JSON.
    # Mirrors the pako-based encoder on the frontend.
    def encode_filter_params(filters)
      return if filters.blank?

      filters = filters.to_unsafe_h if filters.respond_to?(:to_unsafe_h)
      Base64.urlsafe_encode64(Zlib::Deflate.deflate(JSON.generate(filters)), padding: false)
    end

    # Accepts a base64url-encoded zlib-compressed JSON string, and returns a
    # filters hash. Filters over the size limits are ignored, unless
    # raise_if_too_large is set.
    def decode_filter_params(value, raise_if_too_large: false)
      return value unless value.is_a?(String)
      return {} if value.blank?
      raise FilterParamsTooLargeError if value.bytesize > MAX_ENCODED_FILTER_PARAMS_SIZE

      decoded = begin
        padded = value.ljust((value.length + 3) & ~3, "=")
        raw = Base64.urlsafe_decode64(padded)
        json = begin
          inflate_filter_params(raw)
        rescue Zlib::Error
          raw
        end
        JSON.parse(json)
      rescue ArgumentError, JSON::ParserError
        nil
      end
      return decoded if decoded.is_a?(Hash)

      parsed = begin
        JSON.parse(value)
      rescue JSON::ParserError
        nil
      end
      parsed.is_a?(Hash) ? parsed : {}
    rescue FilterParamsTooLargeError
      raise if raise_if_too_large

      {}
    end

    def flatten_hash(hash, prefix = "", separator = "_")
      hash.reduce({}) do |acc, item|
        case item[1]
        when Hash
          acc.merge(flatten_hash(item[1], "#{prefix}#{item[0]}#{separator}"))
        else
          acc.merge("#{prefix}#{item[0]}" => item[1])
        end
      end
    end

    def base(hash, key, tokens) # recursive
      hash.empty? && hash = {columns: [], associations: recursive_hash}
      if tokens.empty?
        # base case
        hash[:columns] << key
      else
        # recursive case
        # hash[:associations] ||= {}
        hash[:associations][key] = base(hash[:associations][key], tokens.shift, tokens)
      end
      hash
    end

    private

    # Inflates in chunks, so it stops at the limit instead of holding all the output in memory.
    def inflate_filter_params(raw)
      json = +"".b
      inflater = Zlib::Inflate.new
      inflater.inflate(raw) do |chunk|
        json << chunk
        raise FilterParamsTooLargeError if json.bytesize > MAX_FILTER_PARAMS_SIZE
      end
      inflater.finish
      json
    ensure
      inflater&.close
    end
  end
end

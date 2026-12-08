module Catalyst::Utils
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

    def normalize_identifiers(value)
      Array(value).flat_map { |item| item.to_s.split(",") }.map(&:strip).reject(&:blank?)
    end

    # Normalises phone input to E.164-ish form: strips formatting characters
    # and prefixes bare numbers with the app's configured default country code.
    # Numbers longer than 10 digits are assumed to already carry a country
    # code (NANP subscriber numbers are 10 digits) and only get a leading "+".
    def normalize_phone(value)
      Array(value).filter_map do |item|
        digits = item.to_s.gsub(/[^0-9+]/, "")
        next if digits.blank?

        next digits if digits.start_with?("+")
        next "+#{digits}" if digits.length > 10

        "#{Catalyst.config.omni_channel.default_country_code}#{digits}"
      end
    end

    def inline_blob_path(blob)
      Rails.application.routes.url_helpers.rails_blob_path(blob, disposition: "inline", only_path: true)
    end

    # Encodes filter params as zlib-compressed, base64url-encoded JSON.
    # Mirrors the pako-based encoder on the frontend.
    def encode_filter_params(filters)
      return if filters.blank?

      filters = filters.to_unsafe_h if filters.respond_to?(:to_unsafe_h)
      Base64.urlsafe_encode64(Zlib::Deflate.deflate(JSON.generate(filters)), padding: false)
    end

    # Accepts a base64url-encoded zlib-compressed JSON string, and returns a
    # filters hash.
    def decode_filter_params(value)
      return value unless value.is_a?(String)
      return {} if value.blank?

      decoded = begin
        padded = value.ljust((value.length + 3) & ~3, "=")
        raw = Base64.urlsafe_decode64(padded)
        json = begin
          Zlib::Inflate.inflate(raw)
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
  end
end

module Catalyst
  module BreadcrumbChainHelper
    def normalize_ct_bc(ct_bc_param)
      return [] if ct_bc_param.blank?

      if ct_bc_param.is_a?(Array)
        return ct_bc_param.map do |e|
          e.is_a?(ActionController::Parameters) ? e.to_unsafe_h : e
        end
      end

      hash = ct_bc_param.is_a?(ActionController::Parameters) ? ct_bc_param.to_unsafe_h : ct_bc_param
      return [] unless hash.is_a?(Hash)

      if hash.key?("model") || hash.key?(:model)
        [hash]
      else
        hash.sort_by { |k, _| k.to_i }.map(&:last).select do |v|
          v.is_a?(Hash) || v.is_a?(ActionController::Parameters)
        end.map { |v| v.is_a?(ActionController::Parameters) ? v.to_unsafe_h : v }
      end
    end

    def build_ct_bc_chain(new_entry, existing_ct_bc = nil)
      chain = normalize_ct_bc(existing_ct_bc)
      new_model = new_entry["model"] || new_entry[:model]
      new_id = new_entry["id"] || new_entry[:id]
      truncate_idx = chain.index do |entry|
        (entry["model"] || entry[:model]) == new_model && (entry["id"] || entry[:id]) == new_id
      end
      chain = chain[0...truncate_idx] if truncate_idx
      chain + [new_entry]
    end

    def ct_bc_query_string(chain)
      return "" if chain.blank?

      chain.each_with_index.map do |entry, idx|
        entry.to_query("ct_bc[#{idx}]")
      end.join("&")
    end

    def append_query_to_url(url, query_string)
      return url if query_string.blank?

      separator = url.include?("?") ? "&" : "?"
      "#{url}#{separator}#{query_string}"
    end

    def append_ct_bc_to_url(url, chain)
      return url if url.blank? || chain.blank?

      uri = URI.parse(url)
      query_params = Rack::Utils.parse_nested_query(uri.query)
      query_params["ct_bc"] = chain
      uri.query = query_params.to_query
      uri.to_s
    rescue URI::InvalidURIError
      url
    end

    def ct_bc_from_url(url)
      query = url.present? ? URI.parse(url).query : nil
      query.present? ? Rack::Utils.parse_nested_query(query)["ct_bc"] : nil
    rescue URI::InvalidURIError
      nil
    end
  end
end

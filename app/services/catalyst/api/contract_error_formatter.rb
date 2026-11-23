module Catalyst::Api
  module ContractErrorFormatter
    def self.format_contract_errors(errors_hash)
      lines = []
      errors_hash.each do |key, value|
        Array(value).each do |message|
          lines << "#{key}: #{message}"
        end
      end

      (["Invalid params"] + lines).join("\n")
    end
  end
end

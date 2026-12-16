# frozen_string_literal: true

require_relative "dsl_constants"

module Catalyst
  # Plain Ruby, no ActiveSupport: the Catalyst/TitleCase cop loads it outside Rails.
  module TitleCase
    SEPARATOR = %r{([\s/]+)}
    WORD = /[[:alnum:]]/
    SEGMENT = /[[:alpha:]][[:alnum:]]*/
    SURROUNDING_PUNCTUATION = /\A[^[:alnum:]]+|[^[:alnum:]]+\z/
    # Words with a later capital (eBay, iPhone) keep their casing.
    CAPITALIZABLE = /\A[^[:alnum:]]*[[:lower:]](?![[:alnum:]]*[[:upper:]])/
    DEFAULT_ACRONYMS = DslConstants::TITLE_CASE_ACRONYMS.to_h { |acronym| [acronym.downcase, acronym] }.freeze

    module_function

    def titleize(text, acronyms: [])
      map = acronym_map(acronyms)
      tokens = text.split(SEPARATOR)
      word_indexes = tokens.each_index.select { |index| tokens[index].match?(WORD) }

      tokens.each_with_index.map do |token, index|
        next token unless word_indexes.include?(index)

        edge = index == word_indexes.first || index == word_indexes.last
        capitalize_word(apply_acronyms(token, map), edge:)
      end.join
    end

    def fix_acronyms(text, acronyms: [])
      apply_acronyms(text, acronym_map(acronyms))
    end

    def apply_acronyms(text, map)
      text.gsub(SEGMENT) { |segment| acronym_for(segment, map) || segment }
    end

    def acronym_for(segment, map)
      map[segment.downcase] || (segment.end_with?("s") && map[segment[0..-2].downcase]&.+("s"))
    end

    def capitalize_word(word, edge:)
      bare = word.gsub(SURROUNDING_PUNCTUATION, "").downcase
      return word.downcase if DslConstants::TITLE_CASE_LOWERCASE_WORDS.include?(bare)
      return word.downcase if !edge && DslConstants::TITLE_CASE_MINOR_WORDS.include?(bare)

      word.sub(CAPITALIZABLE) { |match| match[0..-2] + match[-1].upcase }
    end

    def acronym_map(extra)
      return DEFAULT_ACRONYMS if extra.empty?

      DEFAULT_ACRONYMS.merge(extra.to_h { |acronym| [acronym.downcase, acronym] })
    end

    private_class_method :apply_acronyms, :acronym_for, :capitalize_word, :acronym_map
  end
end

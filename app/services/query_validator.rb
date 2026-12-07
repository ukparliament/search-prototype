# frozen_string_literal: true

class QueryValidator
  COMPONENT_TEMPLATES = [
    { name: :boolean_operator, structure: [:boolean_operator] },
    { name: :modifier_operator, structure: [:modifier_operator] },
    { name: :all_records, structure: [:wildcard, :field_separator, :wildcard] },
    { name: :url, structure: [:http_scheme, :string] },
    { name: :url, structure: [:https_scheme, :string] },
    { name: :specified_field_with_quoted_phrase, structure: [:string, :field_separator, :double_quote, :string, :double_quote] },
    { name: :specified_field_with_quoted_phrase, structure: [:string, :field_separator, :single_quote, :string, :single_quote] },
    { name: :specified_field_no_expansion, structure: [:string, :field_separator, :opening_bracket, :string, :closing_bracket] },
    { name: :specified_field_wildcard, structure: [:string, :field_separator, :wildcard] },
    { name: :specified_field, structure: [:string, :field_separator, :string] },
    { name: :quoted_phrase, structure: [:double_quote, :string, :double_quote] },
    { name: :quoted_phrase, structure: [:single_quote, :string, :single_quote] },
    { name: :no_expansion, structure: [:opening_bracket, :string, :closing_bracket] },
    { name: :unquoted_word, structure: [:string] }
  ].freeze

  attr_reader :tokens

  def initialize(tokens)
    @tokens = tokens
  end

  ##
  # Method to build token sets from the query string and submit them to be checked
  def process
    matches = []
    start_position = 0
    end_position = tokens.length - 1

    while start_position < tokens.length do
      match = component_match_for_tokens(tokens[start_position..end_position], start_position, end_position)

      if match.nil?
        pp "No match with start position #{start_position} and end position #{end_position}"

        # shift the end position back one, so that we're comparing with the next longest set
        end_position = end_position - 1
        pp "End position is now #{end_position}"
      else
        pp "Found match with start position #{start_position} and end position #{end_position}"
        # we got a match for this token set - record it
        matches << match

        # move the start position forwards to just after the end position & reset the end position
        start_position = end_position + 1
        end_position = tokens.length - 1
      end
    end

    # return matches
    matches
  end

  ##
  # Method to iterate through all components for a set of evaluated tokens
  def component_match_for_tokens(evaluated_tokens, start_position, end_position)
    COMPONENT_TEMPLATES.each do |component_template|
      result = compare_tokens_with_component(evaluated_tokens, component_template, start_position, end_position)

      # we stop on the first template that matches
      return result unless result.nil?
    end

    # returns nil if we never match anything for this token set
    nil
  end

  ##
  # Method to check whether a given set of sequential tokens is a match for the structure of a known component.
  # Accepts the tokens we're checking, the component we're checking against, and the position we're currently
  # starting from.
  # Returns nil if there is no match.
  # Returns a QueryComponent object if there is a match, which will include the combined values from the matched
  # tokens.
  def compare_tokens_with_component(evaluated_tokens, component, start_position, end_position)
    return unless evaluated_tokens.map(&:type) == component[:structure]

    QueryComponent.new(type: component[:name],
                       value: evaluated_tokens.map(&:value).join,
                       start_position: start_position,
                       end_position: end_position)
  end

  private

  ##
  # TODO: currently unused - need to figure out a bracket validating approach once everything else works
  def validate_brackets(tokens)
    stack = []
    errors = []

    tokens.each do |token|
      case token.type
      when :open_bracket
        stack << token

      when :close_bracket
        if stack.empty?
          # error for unexpected closing bracket
          errors << QueryValidationError(token)
        else
          stack.pop
        end
      else
        next
      end
    end

    stack.each do |token|
      # error for missing closing bracket
      errors << QueryValidationError(token)
    end

    errors
  end
end

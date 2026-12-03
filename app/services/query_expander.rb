# frozen_string_literal: true

##
# QueryExpander is an orchestration class to handle the query expansion process:
#
# - Accepts a search query which is passed on to the tokeniser.
#
# - The returned tokens are then processed iteratively:
#   - Expanded terms are obtained through the ses_query class.
#   - Expanded fields are obtained through the field_expander class.
#   - The above information is passed to the term_expander class to obtain an expanded query string for the term
#     represented by the token.
#   - The token is added to a processed_tokens array.
#   - In some cases, complex queries will require the processing of sub queries; a sub_query_tokeniser and
#     sub_query_expander are used for this purpose. These are the same class as the standard tokeniser and query
#     expander (this class) broken out (primarily) for ease of testing.
#
# - Finally, the processed tokens array is passed to the term_combiner class to combine all terms into a fully
# assembled expanded query string, which is then returned.

class QueryExpander
  attr_reader :search_query, :ses_query, :tokeniser, :field_expander, :term_expander, :term_combiner,
              :sub_query_tokeniser, :sub_query_expander

  # matches Lucene query characters, captured as group 1
  SPECIAL_CHARS = /([+\-!(){}\[\]^"~:\\\/]|&&|\|\|)/

  def initialize(search_query, ses_query = SesQuery::Search, tokeniser = Tokeniser,
                 field_expander = FieldExpander, term_expander = TermExpander, term_combiner = TermCombiner,
                 sub_query_tokeniser = Tokeniser, sub_query_expander = QueryExpander)
    @search_query = search_query
    @ses_query = ses_query
    @tokeniser = tokeniser
    @field_expander = field_expander
    @term_expander = term_expander
    @term_combiner = term_combiner
    @sub_query_tokeniser = sub_query_tokeniser
    @sub_query_expander = sub_query_expander
  end

  # TODO: refactor out basic string processing to private methods
  def expand_query
    tokens = tokeniser.new(search_query).tokenise
    processed_tokens = []

    puts "Tokens: #{tokens}" if Rails.env.development? || Rails.env.test?

    tokens.each do |label, value|
      puts "Processing token: #{label}: #{value}" if Rails.env.development? || Rails.env.test?

      if label == :boolean_operator
        processed_tokens << process_operator_token(value)
      elsif label == :modifier_operator
        processed_tokens << process_operator_token(value)
      elsif label == :all_records
        processed_tokens << process_all_records_token(value)
      elsif label == :parenthesis
        processed_tokens << process_parenthesis_token(value)
      elsif label == :url
        processed_tokens << process_url_token(value)
      elsif label == :uri_field
        processed_tokens << process_uri_field_token(value)
      elsif label == :specified_field_multiple_values
        processed_tokens << process_specified_field_multiple_values(value)
      elsif label == :specified_field_with_quoted_phrase
        processed_tokens << process_specified_field_with_quoted_phrase_token(value)
      elsif label == :specified_field_no_expansion
        processed_tokens << process_specified_field_no_expansion_token(value)
      elsif label == :specified_field_wildcard
        processed_tokens << process_specified_field_wildcard_token(value)
      elsif label == :specified_field
        processed_tokens << process_specified_field_token(value)
      elsif label == :quoted_phrase
        processed_tokens << process_quoted_phrase_token(value)
      elsif label == :no_expansion
        processed_tokens << process_no_expansion_token(value)
      elsif label == :unquoted_phrase
        processed_tokens << process_unquoted_phrase_token(value)
      else
        puts "Unmatched token type #{label} for #{value}" if Rails.env.development? || Rails.env.test?
        next
      end
      puts "Processed tokens: #{processed_tokens}" if Rails.env.development? || Rails.env.test?
    end

    puts "Final Processed tokens: #{processed_tokens}" if Rails.env.development? || Rails.env.test?
    term_combiner.new(processed_tokens.compact).combine_terms
  end

  private

  def process_unquoted_phrase_token(value)
    search_term = value
    expanded_fields = field_expander.new("none").expand_fields
    ses_data = ses_query.new(term: search_term).data
    term_expander.new(expanded_fields: expanded_fields, ses_data: ses_data, search_term: search_term).expand_terms
  end

  def process_no_expansion_token(value)
    value.delete_prefix("[").delete_suffix("]")
  end

  def process_quoted_phrase_token(value)
    puts "Processing quoted phrase token: #{value}" if Rails.env.development? || Rails.env.test?

    search_term = value
    expanded_fields = field_expander.new("none").expand_fields
    ses_data = ses_query.new(term: search_term, exact_match: true).data

    # the value will have been stripped of its quotes, so we need to reintroduce those
    search_term = "\"#{search_term}\""

    # Exact match should be true for quoted phrases
    term_expander.new(expanded_fields: expanded_fields, ses_data: ses_data, search_term: search_term, exact_match: true).expand_terms
  end

  def process_specified_field_token(value)
    search_term = value.partition(":").last
    field_name = value.partition(":").first

    expanded_fields = field_expander.new(field_name).expand_fields
    include_topics = expanded_fields[:requires_topics] ? true : false

    # Only fetch SES data if field expansion has left us with fields that would need it (e.g. text or SES fields)
    ses_data = expanded_fields[:requires_ses_data] ? ses_query.new(term: search_term, include_topics: include_topics).data : nil

    term_expander.new(expanded_fields: expanded_fields, ses_data: ses_data, search_term: search_term).expand_terms
  end

  def process_specified_field_wildcard_token(value)
    # where the user has specified a wildcard with a field or alias we:
    # - perform field expansion
    # - don't perform term expansion
    # 
    search_term = value.partition(":").last
    field_name = value.partition(":").first
    expanded_fields = field_expander.new(field_name).expand_fields
    term_expander.new(expanded_fields: expanded_fields, search_term: search_term).expand_terms
  end

  def process_specified_field_no_expansion_token(value)
    field_name = value.partition(":").first

    # This is also used for date ranges, so we need to differentiate between the two
    if field_name == 'date' || field_name.last(3) == '_dt'
      # this is a date range query
      search_term = value.partition(":").last
    else
      # this is a request not to expand the provided term
      # delete unwanted []; expand fields using blank SES data
      search_term = value.partition(":").last.delete_prefix("[").delete_suffix("]")
    end

    expanded_fields = field_expander.new(field_name).expand_fields
    term_expander.new(expanded_fields: expanded_fields, search_term: search_term).expand_terms
  end

  ##
  # This processing step captures multi-value inputs
  # e.g.: field_name:("A value" OR "Another value")
  # The sub query tokeniser class is used to produce a restructured version of this query, in the following format:
  # "field_name:\"A value\" OR field_name:\"Another value\""
  # This is then passed to the sub query expander, effectively starting over with the new query format
  def process_specified_field_multiple_values(value)
    search_terms = value.partition(":").last.delete_prefix('(').delete_suffix(')')
    field_name = value.partition(":").first

    # generate tokens from the search terms
    tokens = sub_query_tokeniser.new(search_terms).tokenise
    puts "Sub query tokens: #{tokens}" if Rails.env.test?

    # restructure tokens to include field name before each search term
    sub_query_components = tokens.map do |token|
      case token.first
      when :boolean_operator, :modifier_operator, :parenthesis
        # return unchanged
        token.last
      when :unquoted_phrase
        # prepend with field name
        "#{field_name}:#{token.last}"
      when :quoted_phrase
        # prepend with field name
        # wrap search term in quotes
        "#{field_name}:\"#{token.last}\""
      else
        raise QueryExpansionError, msg: "Unsupported token type: #{token.first}"
      end
    end

    restructured_query = sub_query_components.join(" ")
    puts "Multi-value handler restructured the tokens as the following sub query: #{restructured_query}" if Rails.env.development? || Rails.env.test?

    sub_query_expander.new(restructured_query).expand_query
  end

  def process_specified_field_with_quoted_phrase_token(value)
    # For quoted phrases, the user expectation is that the phrase is passed to Solr as-is
    # However, if the complete phrase is matched by SES, we search for that instead

    search_term = value.partition(":").last.delete_prefix('"').delete_suffix('"')
    field_name = value.partition(":").first

    expanded_fields = field_expander.new(field_name).expand_fields
    include_topics = expanded_fields[:requires_topics] ? true : false

    # Only fetch SES data if field expansion has left us with fields that would need it (e.g. text or SES fields)
    ses_data = expanded_fields[:requires_ses_data] ? ses_query.new(term: search_term, include_topics: include_topics, exact_match: true).data : nil

    term_expander.new(expanded_fields: expanded_fields, ses_data: ses_data, search_term: search_term, exact_match: true).expand_terms
  end

  def process_uri_field_token(value)
    search_term = value.partition(":").last.gsub(SPECIAL_CHARS, '\\\\\1')
    field_name = value.partition(":").first

    "#{field_name}:#{search_term}"
  end

  def process_url_token(value)
    # If Solr receives a bunch of special characters it will indiscriminately escape them all itself, which
    # has the unfortunate side effect of wildcard (* and ?) characters being parsed as text only. We need to
    # escape special characters (except wildcards) before submitting the search.
    value.gsub(SPECIAL_CHARS, '\\\\\1')
  end

  def process_operator_token(value)
    # No processing required for operators
    value
  end

  def process_parenthesis_token(value)
    # No processing required for brackets
    value
  end

  def process_all_records_token(value)
    # No processing required for *:*
    value
  end

end
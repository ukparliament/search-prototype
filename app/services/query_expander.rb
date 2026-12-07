# frozen_string_literal: true

##
# QueryExpander is an orchestration class to handle the query expansion process:
#
# - Accepts a search query which is passed on to the tokeniser.
#
# - The returned query_components are then processed iteratively:
#   - Expanded terms are obtained through the ses_query class.
#   - Expanded fields are obtained through the field_expander class.
#   - The above information is passed to the term_expander class to obtain an expanded query string for the term
#     represented by the query_component.
#   - The query_component is added to an expanded_query array.
#
# - Finally, the expanded_query array is passed to the term_combiner class to combine all terms into a fully
# assembled expanded query string, which is then returned.

class QueryExpander
  attr_reader :search_query, :ses_query, :tokeniser, :query_validator, :query_pre_processor, :field_expander,
              :term_expander, :term_combiner

  # matches Lucene query characters, captured as group 1
  SPECIAL_CHARS = /([+\-!(){}\[\]^"~:\\\/]|&&|\|\|)/

  def initialize(search_query:,
                 ses_query: SesQuery,
                 tokeniser: Tokeniser,
                 query_validator: QueryValidator,
                 query_pre_processor: QueryPreProcessor,
                 field_expander: FieldExpander,
                 term_expander: TermExpander,
                 term_combiner: TermCombiner)
    @search_query = search_query
    @ses_query = ses_query
    @tokeniser = tokeniser
    @query_validator = query_validator
    @query_pre_processor = query_pre_processor
    @field_expander = field_expander
    @term_expander = term_expander
    @term_combiner = term_combiner
  end

  # TODO: refactor out basic string processing to private methods
  def expand_query
    unprocessed_tokens = tokeniser.new(search_query).tokenise

    # ---
    # The unprocessed tokens are passed to the query validator which interprets them as a series of discrete
    # query components. TODO: This class will return any validation errors found during this process.
    # ---
    validation_results = query_validator.new(unprocessed_tokens).process

    query_components = query_pre_processor.new(validation_results).process

    expanded_query = []

    puts "query_components: #{query_components}" if Rails.env.development? || Rails.env.test?

    query_components.each do |query_component|
      puts "Processing query_component: #{query_component.type}: #{query_component.value}" if Rails.env.development? || Rails.env.test?

      if [:opening_parenthesis, :closing_parenthesis, :opening_bracket, :closing_bracket].include?(query_component.type)
        expanded_query << process_parenthesis_token(query_component.value)
      elsif query_component.type == :boolean_operator
        expanded_query << process_operator_token(query_component.value)
      elsif query_component.type == :modifier_operator
        expanded_query << process_operator_token(query_component.value)
      elsif query_component.type == :all_records
        expanded_query << process_all_records_token(query_component.value)
      elsif query_component.type == :url
        expanded_query << process_url_token(query_component.value)
      elsif query_component.type == :uri_field
        expanded_query << process_uri_field_token(query_component.value)
      elsif query_component.type == :specified_field_with_quoted_phrase
        expanded_query << process_specified_field_with_quoted_phrase_token(query_component.value)
      elsif query_component.type == :specified_field_no_expansion
        expanded_query << process_specified_field_no_expansion_token(query_component.value)
      elsif query_component.type == :specified_field_wildcard
        expanded_query << process_specified_field_wildcard_token(query_component.value)
      elsif query_component.type == :specified_field
        expanded_query << process_specified_field_token(query_component.value)
      elsif query_component.type == :quoted_phrase
        expanded_query << process_quoted_phrase_token(query_component.value)
      elsif query_component.type == :no_expansion
        expanded_query << process_no_expansion_token(query_component.value)
      elsif query_component.type == :unquoted_phrase
        expanded_query << process_unquoted_phrase_token(query_component.value)
      else
        raise "Unmatched query_component type: #{query_component.type} for #{query_component.value}"
      end
      puts "Expanded query: #{expanded_query}" if Rails.env.development? || Rails.env.test?
    end

    puts "Final Expanded query: #{expanded_query}" if Rails.env.development? || Rails.env.test?
    term_combiner.new(expanded_query).combine_terms
  end

  private

  def process_unquoted_phrase_token(value)
    search_term = value
    expanded_fields = field_expander.new("none").expand_fields
    ses_data = ses_query.new({ value: search_term }).data
    term_expander.new(expanded_fields: expanded_fields, ses_data: ses_data, search_term: search_term).expand_terms
  end

  def process_no_expansion_token(value)
    value.delete_prefix("[").delete_suffix("]")
  end

  def process_quoted_phrase_token(value)
    puts "Processing quoted phrase query_component: #{value}" if Rails.env.development? || Rails.env.test?

    expanded_fields = field_expander.new("none").expand_fields
    ses_data = ses_query.new({ value: value }, exact_match: true).data

    # the value will have been stripped of its quotes, so we need to reintroduce those
    search_term = "\"#{value}\""

    # Exact match should be true for quoted phrases
    term_expander.new(expanded_fields: expanded_fields, ses_data: ses_data, search_term: search_term, exact_match: true).expand_terms
  end

  def process_specified_field_token(value)
    search_term = value.partition(":").last
    field_name = value.partition(":").first
    expanded_fields = field_expander.new(field_name).expand_fields
    ses_data = ses_query.new({ value: search_term }).data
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

  def process_specified_field_with_quoted_phrase_token(value)
    # For quoted phrases, the user expectation is that the phrase is passed to Solr as-is
    # However, if the complete phrase is matched by SES, we search for that instead

    search_term = value.partition(":").last.delete_prefix('"').delete_suffix('"')
    field_name = value.partition(":").first

    ses_data = ses_query.new({ value: search_term }, exact_match: true).data
    expanded_fields = field_expander.new(field_name).expand_fields

    # we stripped the quotes to facilitate querying SES, so we need to add them back in again here
    quoted_search_term = "\"#{search_term}\""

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
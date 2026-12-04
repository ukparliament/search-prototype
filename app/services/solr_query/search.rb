# frozen_string_literal: true

class SolrQuery::Search < SolrQuery

  attr_reader :query, :page, :results_per_page, :filter, :sort_by, :expanded_types, :show_detailed, :query_expander,
              :api_client, :api_error_handler

  FACETS = ['type_sesrollup', 'legislature_ses', 'date_year', 'date_month', 'session_s', 'department_ses',
            'member_ses', 'primaryMember_ses', 'answeringMember_ses', 'legislativeStage_ses',
            'legislationTitle_ses', 'legislationTitle_s' 'publisher_ses', 'subject_ses', 'subject_s'].freeze

  def initialize(query: nil, page: nil, results_per_page: nil, filter: {}, sort_by: nil,
                 expanded_types: nil, show_detailed: nil, query_expander: QueryExpander,
                 api_client: ApiClient::Post, api_error_handler: ApiErrorHandler)
    super(api_client: api_client, api_error_handler: api_error_handler)
    @query = query
    @page = page
    @results_per_page = results_per_page&.to_i
    @filter = filter
    @sort_by = sort_by
    @expanded_types = expanded_types
    @show_detailed = show_detailed
    @query_expander = query_expander
  end

  def data
    # set up request
    request = api_client.new(uri: build_uri, params: search_params, headers: request_headers)

    # make request & handle any errors in response
    response = api_error_handler.new(response: request.response).handle_errors

    process_response(response)
  end

  def start
    # offset number of rows
    # start at 0 (the first record) by default:
    return 0 if user_requested_page.zero? || user_requested_page.blank?

    current_page * rows
  end

  def user_requested_page
    # this is the 1-indexed (we assume) user requested page (from the url)
    page.to_i&.zero? ? 1 : page.to_i
  end

  def current_page
    # this is the solr zero-indexed page number; subtract 1 from what the user asked for
    user_requested_page - 1
  end

  def search_query
    return if query.blank?

    QueryStringProcessor.new(query).normalise_quotes
  end

  def rows
    # number of results per page; default is 10 in SOLR
    return 20 if results_per_page.blank? || results_per_page.zero?

    results_per_page
  end

  def search_filter
    # search filter submitted as fq
    # "fq": ["field_name:value1", "field_name:value2", ...],

    # input data ('filter') is a params object, e.g.:
    # {"type_sesrollup"=>["445871", "90996"]}

    # filters are tagged so that they can be excluded from facet counts
    # "filter": "{!tag=TAGNAME}field_name:term",

    # Alternative syntax for logical union of multiple values for the same field:
    # &fq={!tag=COLOR}color:(Blue Black)

    filter.to_h.flat_map do |field_name, values|
      "{!tag=#{field_name}}#{field_name}:(#{values.join(" ")})"
    end
  end

  def sort
    return 'date_dt desc' if sort_by == "date_desc"
    return 'date_dt asc' if sort_by == "date_asc"

    'date_dt desc'
  end

  ##
  # Returns the fields listed by SolrSearch.facet_fields in JSON format as required by the JSON facet,
  # see: https://solr.apache.org/guide/solr/9_2/query-guide/json-facet-api.html
  def facet_hash
    # hash with keys as names of facets

    ret = {}
    SolrQuery::Search::FACETS.each do |field_name|
      ret[field_name] = {
        "type" => facet_type(field_name),
        "field" => field_name,
        "limit" => facet_limit(field_name),
        "mincount" => facet_mincount(field_name),
        "domain" => { excludeTags: field_name }
      }
    end

    ret.to_json
  end

  def facet_type(field_name)
    arr = []
    return "terms" unless arr.include?(field_name)

    " " # replacement type
  end

  def facet_limit(field_name)
    facet_names = ["type_sesrollup"]

    return 100 unless facet_names.include?(field_name)

    -1
  end

  def facet_mincount(field_name)
    arr = []
    return 1 unless arr.include?(field_name)

    0 # replacement mincount
  end

  def field_list
    # Fields required from initial search; as few as possible for speed
    'uri type_ses subtype_ses'
  end

  def expanded_query
    raise MissingParameterError, :query unless search_query.present?

    expanded_query = query_expander.new(search_query).expand_query

    raise QueryExpansionError, search_query if expanded_query.blank?

    expanded_query
  end

  private

  def process_response(response)
    ret = {}
    search_params = {}
    search_params[:query] = query unless query.nil?
    search_params[:page] = page unless page.nil?
    search_params[:results_per_page] = results_per_page unless results_per_page.nil?
    search_params[:filter] = filter unless filter.nil?
    search_params[:sort_by] = sort_by unless sort_by.nil?
    search_params[:show_detailed] = show_detailed unless show_detailed.nil?
    search_params[:expanded_types] = expanded_types unless expanded_types.nil?

    ret[:search_parameters] = search_params
    ret[:data] = response
    ret
  end

  def search_params
    {
      q: expanded_query,
      'q.op': 'AND',
      fq: search_filter,
      fl: field_list,
      start: start,
      rows: rows,
      sort: sort,
      'json.facet': facet_hash,
      defType: 'edismax',
      debug: 'query'
    }
  end
end
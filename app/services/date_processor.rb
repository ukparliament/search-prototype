class DateProcessor
  attr_reader :search_term

  SUPPORTED_DATE_SHORTHANDS = ['today', 'yesterday', 'thisweek', 'this week', 'lastweek', 'last week', 'thismonth',
                               'this month', 'lastmonth', 'last month', 'thisyear', 'this year', 'lastyear',
                               'last year']

  TIMEZONE = ActiveSupport::TimeZone["Europe/London"]

  def initialize(search_term)
    @search_term = search_term
  end

  ##
  # Method to interpret search terms provided against a date field
  # Detects shorthand strings (e.g. 'today'), or interprets as a date string (e.g. '20/09/2022')
  def generate_date_string
    SUPPORTED_DATE_SHORTHANDS.include?(search_term) ? parse_shorthand : parse_date
  end

  private

  ##
  # evaluates provided shorthand date
  # returns a formated Solr date range
  def parse_shorthand
    case search_term
    when "today"
      start_date = Date.today
      range_start = local_time(start_date.year, start_date.month, start_date.day)
      range_end = range_start.end_of_day

    when "yesterday"
      start_date = Date.yesterday
      range_start = local_time(start_date.year, start_date.month, start_date.day)
      range_end = range_start.end_of_day

    when "thisweek", "this week"
      start_date = Date.today.beginning_of_week
      range_start = local_time(start_date.year, start_date.month, start_date.day)
      range_end = range_start.end_of_week

    when "lastweek", "last week"
      start_date = Date.today.last_week.beginning_of_week
      range_start = local_time(start_date.year, start_date.month, start_date.day)
      range_end = range_start.end_of_week

    when "thismonth", "this month"
      start_date = Date.today.beginning_of_month
      range_start = local_time(start_date.year, start_date.month, start_date.day)
      range_end = range_start.end_of_month

    when "lastmonth", "last month"
      start_date = Date.today.last_month.beginning_of_month
      range_start = local_time(start_date.year, start_date.month, start_date.day)
      range_end = range_start.end_of_month

    when "thisyear", "this year"
      start_date = Date.today.beginning_of_year
      range_start = local_time(start_date.year, start_date.month, start_date.day)
      range_end = range_start.end_of_year

    when "lastyear", "last year"
      start_date = Date.today.last_year.beginning_of_year
      range_start = local_time(start_date.year, start_date.month, start_date.day)
      range_end = range_start.end_of_year

    else
      # Raise an error if a supposedly supported shorthand doesn't have any supporting logic here
      raise QueryExpansionError
    end

    format_as_solr_date_range(range_start, range_end)
  end

  ##
  # Accepts a date string
  # Can be a range using ".." or " TO " as the separator
  # Also works with single dates, however this will return the string unaltered unless day_as_range is true, in
  # which a range is constructed representing the entire day
  def parse_date
    # strip [] if present
    input = search_term.delete_prefix("[").delete_suffix("]")

    if input.split("..").size > 1
      # the user provided a date range using ".."
      components = input.split("..")

      if ["*", "NOW"].any? { |solr_syntax| components.first.include?(solr_syntax) }
        # Pass directly to Solr unmodified
        range_start = components.first
      else
        # parse as a time
        range_start = interpret_as_local_time(components.first)
      end

      if ["*", "NOW"].any? { |solr_syntax| components.last.include?(solr_syntax) }
        # Pass directly to Solr unmodified
        range_end = components.last
      else
        # parse as a time
        range_end = interpret_as_local_time(components.last).end_of_day
      end

    elsif input.split(" TO ").size > 1
      # the user provided a date range using " TO "
      components = input.split(" TO ")

      if ["*", "NOW"].any? { |solr_syntax| components.first.include?(solr_syntax) }
        # Pass directly to Solr unmodified
        range_start = components.first
      else
        # parse as a time
        range_start = interpret_as_local_time(components.first)
      end

      if ["*", "NOW"].any? { |solr_syntax| components.last.include?(solr_syntax) }
        # Pass directly to Solr unmodified
        range_end = components.last
      else
        # parse as a time
        range_end = interpret_as_local_time(components.last).end_of_day
      end

    else
      # the user has provided a single date, which could be:
      # A day --> Range should represent the full day
      # A month --> Range should represent the full month
      # A year --> Range should represent the full year

      case input
      when /\A\d{2}[\/-]\d{4}\z/
        # 07/2026 or 07-2026 (entire month)
        month, year = input.split(/[\/-]/).map(&:to_i)
        range_start = local_time(year, month, 1)
        range_end = range_start.end_of_month
      when /\A\d{4}[\/-]\d{2}\z/
        # 2026/07 or 2026-07 (entire month)
        year, month = input.split(/[\/-]/).map(&:to_i)
        range_start = local_time(year, month, 1)
        range_end = range_start.end_of_month
      when /\A\d{2}[\/-]\d{2}\z/
        # 26/07 or 26-07 (entire month)
        year, month = input.split(/[\/-]/).map(&:to_i)
        range_start = local_time(year, month, 1)
        range_end = range_start.end_of_month
      when /\A\d{4}\z/
        # 2026 (specific year)
        year = input.to_i
        range_start = local_time(year, 1, 1)
        range_end = range_start.end_of_year
      when "*"
        # Don't process the wildcard character at all
        range_start = input
        range_end = input
      else
        # Formats representing a single day we leave to the regular Date parser
        date = Date.parse(input)
        range_start = local_time(date.year, date.month, date.day)
        range_end = range_start.end_of_day
      end
    end

    # pass to date range formatter
    format_as_solr_date_range(range_start, range_end)
  end

  # Parse a provided string as a date and generate a local time from it
  def interpret_as_local_time(string)
    date = Date.parse(string)

    local_time(date.year, date.month, date.day)
  end

  def local_time(year, month, day)
    TIMEZONE.local(year, month, day)
  end

  ##
  # Method to generate a date range string for Solr queries
  # Allows for inclusive or exclusive start/end
  # Must be given a Ruby Time for start/end dates
  # Solr times are recorded in the London time zone but expressed as UTC, so we convert to UTC here
  def format_as_solr_date_range(start_date, end_date)
    formatted_start_date = start_date.is_a?(Time) ? start_date.utc.iso8601(3) : start_date
    formatted_end_date = end_date.is_a?(Time) ? end_date.utc.iso8601(3) : end_date

    "[#{formatted_start_date} TO #{formatted_end_date}]"
  end
end
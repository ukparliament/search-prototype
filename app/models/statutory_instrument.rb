class StatutoryInstrument < Paper

  def initialize(content_type_object_data)
    super
  end

  def self.search_result_solr_fields
    # fields requested in Solr search for search results page
    super << %w[
    abstract_t
    askedToReplyAuthor_ses
    comingIntoForceNotes_t
    comingIntoForce_dt
    commonsLibraryLocation_t
    dateApproved_dt
    dateLaid_dt
    dateMade_dt
    dateWithdrawn_dt
    date_dt
    department_ses
    department_t
    identifier_t
    legislationTitle_ses
    legislationTitle_t
    legislature_ses
    lordsLibraryLocation_t
    memberPrinted_t
    procedure_t
    searcherNote_t
    subject_ses
    subject_t
    title_t
    uri
    withdrawn_b
    ]
  end

  def search_result_content
    get_as_html_from('abstract_t')
  end

  def object_name
    # differs from subtype_or_type as there can be multiple subtypes for SIs

    subtypes = get_all_from('subtype_ses')
    subtypes.blank? ? [type] : subtypes
  end

  def member_name
    get_first_from('memberPrinted_t')
  end

  def is_withdrawn
    get_first_as_boolean_from('withdrawn_b')
  end

  def location_uri
    get_first_from('location_uri')
  end

  def display_link
    # For everything else, where there is no externalLocation, no Link, internalLocation is not surfaced in new Search
    location_uri.blank? ? nil : location_uri
  end
end
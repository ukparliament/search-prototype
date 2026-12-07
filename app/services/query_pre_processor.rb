# frozen_string_literal: true

##
# Processes query components prior to expansion
# Accepts an array of QueryComponents 
class QueryPreProcessor

  attr_reader :components

  def initialize(components)
    @components = components
  end

  def process
    group_unquoted_words_as_phrases(components)
  end

  private

  ##
  # Groups adjacent unquoted words into phrases. This is to allow the terms to be sent to SES for term expansion as
  # a phrase, so that multi-word concepts are detected, but avoids combining words that weren't adjacent in the user's
  # query, which can lead to overexpansion.
  #
  # Experimental: the grouping process now checks for a NOT, + or - (modifier operator token) prior to an unquoted
  # word and will not attempt to group the word with subsequent unquoted words if present. In practice this means:
  # British Airways -> SES looks for "British Airways"
  # -British Airways -> SES looks for British and Airways separately because this actually means "Airways, not British"
  def group_unquoted_words_as_phrases(components)
    # iterates through components and groups all :unquoted_word components as :unquoted_phrases
    # while respecting the structure of the query relative to other terms
    ret = []
    unquoted_words = []
    previous_component = nil

    components.each do |component|
      if component.type == :unquoted_word
        if previous_component && previous_component.type == :modifier_operator
          # this word is modified by the operator, so consider it a separate phrase to any subsequent unquoted words
          ret << previous_component
          ret << component
        else
          # this word may be part of a phrase
          unquoted_words << component
        end
      else
        ret << previous_component if previous_component&.type == :modifier_operator

        # current component is not an unquoted word so merge all unquoted words in the buffer (if any) as a phrase
        unless unquoted_words.empty?
          ret << QueryComponent.new(type: :unquoted_phrase,
                                    value: unquoted_words.join(" "),
                                    start_position: unquoted_words.first.start_position,
                                    end_position: unquoted_words.last.end_position)
          unquoted_words = []
        end

        # keep hold of the current component for the next iteration
        previous_component = component
      end
    end

    # If the final component was a modifier operator, we need to manually add it at the end as the loop won't
    ret << previous_component if previous_component&.type == :modifier_operator

    # finally, if there are any unquoted words left, combine them as a phrase
    unless unquoted_words.empty?
      ret << QueryComponent.new(type: :unquoted_phrase,
                                value: unquoted_words.map(&:value).join(" "),
                                start_position: unquoted_words.first.start_position,
                                end_position: unquoted_words.last.end_position)
    end

    ret
  end
end

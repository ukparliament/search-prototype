# frozen_string_literal: true

##
# Query components are discrete query pieces assembled from combinations of tokens
QueryComponent = Data.define(:type, :value, :start_position, :end_position)

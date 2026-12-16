# frozen_string_literal: true

module GraphQL
  module TrustedDocuments
    # Checks every query of a multiplex before graphql-ruby analyzes and runs it.
    # A query with an error in its context is not run, and the error is returned instead.
    module Trace
      def initialize(trusted_documents_check:, **)
        @trusted_documents_check = trusted_documents_check
        super(**)
      end

      def execute_multiplex(multiplex:)
        multiplex.queries.each { |query| @trusted_documents_check.call(query) }
        super
      end
    end
  end
end

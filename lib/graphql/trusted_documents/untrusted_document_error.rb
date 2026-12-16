# frozen_string_literal: true

module GraphQL
  module TrustedDocuments
    # Added to the response in enforce mode, in place of running the document.
    class UntrustedDocumentError < GraphQL::ExecutionError
      CODE = "UNTRUSTED_DOCUMENT"

      def initialize(message = "This document is not in the trusted documents")
        super(message, extensions: { "code" => CODE })
      end
    end
  end
end

# frozen_string_literal: true

require "digest"
require "graphql"
require_relative "trusted_documents/version"
require_relative "trusted_documents/untrusted_document_error"
require_relative "trusted_documents/check"
require_relative "trusted_documents/trace"
require_relative "trusted_documents/manifest_store"
require_relative "trusted_documents/reloading_store"

module GraphQL
  # Reports or rejects GraphQL documents that are not in a list of trusted documents.
  #
  #   class MySchema < GraphQL::Schema
  #     use GraphQL::TrustedDocuments,
  #       mode: :report,
  #       store: GraphQL::TrustedDocuments::ManifestStore.load("persisted-query-manifest.json"),
  #       on_untrusted: ->(query, digest) { Rails.logger.warn("untrusted document #{digest}") }
  #   end
  module TrustedDocuments
    # - off: check nothing
    # - report: call on_untrusted and run the document
    # - enforce: call on_untrusted and reject the document
    MODES = %i[off report enforce].freeze

    # Called by `GraphQL::Schema.use`.
    #
    # - mode: one of MODES
    # - store: an object whose `include?(digest)` says whether a digest is trusted
    # - skip: `->(query) { ... }`, returning true to leave the query unchecked
    # - on_untrusted: `->(query, digest) { ... }`, called for each untrusted document
    # - on_error: `->(error, query) { ... }`, called in report mode when the store or on_untrusted raises.
    #   Without it the error is raised. In enforce mode the error is always raised.
    def self.use(schema, **)
      schema.trace_with(Trace, trusted_documents_check: Check.new(**))
    end

    # The SHA-256 of the document printed by graphql-ruby, with its definitions sorted by kind and name.
    # Whitespace, comments, commas and the order of definitions do not change the digest.
    def self.digest(document)
      document = GraphQL.parse(document) if document.is_a?(String)
      definitions = document.definitions.sort_by { |definition| [definition.class.name, definition.name.to_s] }
      Digest::SHA256.hexdigest(document.merge(definitions:).to_query_string)
    end
  end
end

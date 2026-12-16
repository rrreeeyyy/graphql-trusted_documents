# frozen_string_literal: true

module GraphQL
  module TrustedDocuments
    # Checks one query against the store. Built once by TrustedDocuments.use and shared by every request.
    class Check
      def initialize(mode:, store:, skip: nil, on_untrusted: nil, on_error: nil)
        unless MODES.include?(mode)
          raise ArgumentError, "Unknown mode: #{mode.inspect} (expected one of #{MODES.map(&:inspect).join(", ")})"
        end
        raise ArgumentError, "store must respond to include?" unless store.respond_to?(:include?)

        @mode = mode
        @store = store
        @skip = skip
        @on_untrusted = on_untrusted
        @on_error = on_error
        freeze
      end

      def call(query)
        return unless check?(query)

        digest = untrusted_digest(query)
        return if digest.nil?

        query.context.add_error(UntrustedDocumentError.new) if @mode == :enforce
        @on_untrusted&.call(query, digest)
      rescue StandardError => e
        handle_error(e, query)
      end

      private

      def check?(query)
        # A partial runs part of a query that was already checked
        @mode != :off && query.is_a?(GraphQL::Query) && !@skip&.call(query)
      end

      # nil when the document is trusted, or when there is no query string or it does not parse.
      # graphql-ruby returns its own error for the latter.
      def untrusted_digest(query)
        document = query.document
        return if document.nil?

        digest = TrustedDocuments.digest(document)
        digest unless @store.include?(digest)
      end

      # In enforce mode an error must not let the document run unchecked, so it is raised.
      def handle_error(error, query)
        raise error if @mode == :enforce || @on_error.nil?

        @on_error.call(error, query)
      end
    end
  end
end

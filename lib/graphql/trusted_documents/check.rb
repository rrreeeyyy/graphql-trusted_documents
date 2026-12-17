# frozen_string_literal: true

module GraphQL
  module TrustedDocuments
    # Checks one query against the store. Built once by TrustedDocuments.use and shared by every request.
    class Check
      def initialize(mode:, store:, skip: nil, on_untrusted: nil)
        validate(mode, store, skip:, on_untrusted:)
        @mode = mode
        @store = store
        @skip = skip
        @on_untrusted = on_untrusted
        freeze
      end

      # Errors from skip, the store and on_untrusted are raised, except a GraphQL::ExecutionError from on_untrusted,
      # which rejects the document with that error.
      def call(query)
        return unless check?(query)

        digest = untrusted_digest(query)
        return if digest.nil?

        begin
          @on_untrusted&.call(query, digest)
        rescue GraphQL::ExecutionError => e
          return query.context.add_error(e)
        end

        query.context.add_error(UntrustedDocumentError.new) if @mode == :enforce
      end

      private

      def validate(mode, store, **callables)
        unless MODES.include?(mode)
          raise ArgumentError, "Unknown mode: #{mode.inspect} (expected one of #{MODES.map(&:inspect).join(", ")})"
        end
        raise ArgumentError, "store must respond to include?" unless store.respond_to?(:include?)

        callables.each do |name, callable|
          raise ArgumentError, "#{name} must respond to call" unless callable.nil? || callable.respond_to?(:call)
        end
      end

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
    end
  end
end

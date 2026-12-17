# frozen_string_literal: true

module GraphQL
  module TrustedDocuments
    # A store that loads the trusted documents with a block, and loads them again when it sees an unknown digest,
    # so that documents added after boot (by a new client deploy) are picked up.
    #
    # It waits `min_interval` seconds between loads, so a flood of unknown digests cannot make it load over and over.
    # The block returns any object with `include?(digest)`, such as a `ManifestStore`.
    #
    #   GraphQL::TrustedDocuments::ReloadingStore.new(min_interval: 10) do
    #     GraphQL::TrustedDocuments::ManifestStore.new(*fetch_manifests)
    #   end
    class ReloadingStore
      MONOTONIC_CLOCK = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }

      def initialize(min_interval:, on_load_error: nil, clock: MONOTONIC_CLOCK, &loader)
        validate(loader, on_load_error)
        @min_interval = min_interval
        @on_load_error = on_load_error
        @clock = clock
        @loader = loader
        @mutex = Mutex.new
        @store = nil
        @attempted_at = nil
      end

      # Loads on the first call. When the block raises, the documents loaded before are kept (none on the first load),
      # and the error goes to on_load_error, or is raised without it.
      def include?(digest)
        return true if @store&.include?(digest)

        reload_if_due
        @store&.include?(digest) || false
      end

      private

      def validate(loader, on_load_error)
        raise ArgumentError, "ReloadingStore needs a block that loads the trusted documents" unless loader
        return if on_load_error.nil? || on_load_error.respond_to?(:call)

        raise ArgumentError, "on_load_error must respond to call"
      end

      def reload_if_due
        @mutex.synchronize do
          # Another thread may have loaded while this one waited for the lock
          return unless due?

          @attempted_at = @clock.call
          load
        end
      end

      def load
        @store = @loader.call
      rescue StandardError => e
        raise if @on_load_error.nil?

        @on_load_error.call(e)
      end

      def due?
        @attempted_at.nil? || @clock.call - @attempted_at >= @min_interval
      end
    end
  end
end

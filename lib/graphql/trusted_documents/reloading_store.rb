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

      def initialize(min_interval:, clock: MONOTONIC_CLOCK, &loader)
        raise ArgumentError, "ReloadingStore needs a block that loads the trusted documents" unless loader

        @min_interval = min_interval
        @clock = clock
        @loader = loader
        @mutex = Mutex.new
        @store = nil
        @attempted_at = nil
      end

      # Loads on the first call. When the block raises, the error is raised and the documents loaded before are kept.
      def include?(digest)
        return true if @store&.include?(digest)

        reload_if_due
        @store&.include?(digest) || false
      end

      private

      def reload_if_due
        @mutex.synchronize do
          # Another thread may have loaded while this one waited for the lock
          return unless due?

          @attempted_at = @clock.call
          @store = @loader.call
        end
      end

      def due?
        @attempted_at.nil? || @clock.call - @attempted_at >= @min_interval
      end
    end
  end
end

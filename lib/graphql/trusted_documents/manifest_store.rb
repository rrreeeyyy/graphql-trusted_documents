# frozen_string_literal: true

require "json"

module GraphQL
  module TrustedDocuments
    # A store built from Apollo persisted query manifests (@apollo/generate-persisted-query-manifest).
    #
    # The digests come from each operation's body, not from Apollo's operation id,
    # because Apollo's id is the SHA-256 of the body as printed by graphql-js.
    class ManifestStore
      FORMAT = "apollo-persisted-query-manifest"
      MANIFEST_VERSION = 1

      def self.load(*paths)
        new(*paths.map { |path| JSON.parse(File.read(path)) })
      end

      def initialize(*manifests)
        @digests = manifests.flat_map { |manifest| digests_in(manifest) }.to_set.freeze
        freeze
      end

      def include?(digest)
        @digests.include?(digest)
      end

      private

      def digests_in(manifest)
        format, version = manifest.values_at("format", "version")
        raise ArgumentError, "Unsupported manifest format: #{format.inspect}" unless format == FORMAT
        raise ArgumentError, "Unsupported manifest version: #{version.inspect}" unless version == MANIFEST_VERSION

        manifest.fetch("operations").map { |operation| TrustedDocuments.digest(operation.fetch("body")) }
      end
    end
  end
end

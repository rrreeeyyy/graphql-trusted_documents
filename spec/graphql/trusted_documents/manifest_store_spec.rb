# frozen_string_literal: true

require "json"
require "tmpdir"

RSpec.describe GraphQL::TrustedDocuments::ManifestStore do
  def manifest(*bodies)
    {
      "format" => "apollo-persisted-query-manifest",
      "version" => 1,
      "operations" => bodies.map.with_index do |body, index|
        { "id" => "apollo-id-#{index}", "name" => "Operation#{index}", "type" => "query", "body" => body }
      end
    }
  end

  describe "#include?" do
    subject(:store) { described_class.new(manifest("query Greeting { greeting }")) }

    it "is true for the digest of an operation in the manifest" do
      expect(store.include?(GraphQL::TrustedDocuments.digest("query Greeting {\n  greeting\n}"))).to be true
    end

    it "is false for the digest of an operation not in the manifest" do
      expect(store.include?(GraphQL::TrustedDocuments.digest("query Other { greeting }"))).to be false
    end

    it "is false for Apollo's operation id" do
      expect(store.include?("apollo-id-0")).to be false
    end
  end

  it "includes the operations of every manifest given" do
    store = described_class.new(manifest("query First { greeting }"), manifest("query Second { greeting }"))

    expect(store.include?(GraphQL::TrustedDocuments.digest("query Second { greeting }"))).to be true
  end

  it "rejects a manifest in another format" do
    expect { described_class.new(manifest.merge("format" => "relay")) }.to raise_error(ArgumentError, /relay/)
  end

  it "rejects a manifest of another version" do
    expect { described_class.new(manifest.merge("version" => 2)) }.to raise_error(ArgumentError, /2/)
  end

  describe ".load" do
    it "reads manifests from JSON files" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "persisted-query-manifest.json")
        File.write(path, JSON.generate(manifest("query Greeting { greeting }")))

        store = described_class.load(path)

        expect(store.include?(GraphQL::TrustedDocuments.digest("query Greeting { greeting }"))).to be true
      end
    end
  end
end

# frozen_string_literal: true

RSpec.describe GraphQL::TrustedDocuments do
  let(:query_type) do
    Class.new(GraphQL::Schema::Object) do
      graphql_name "Query"
      field :greeting, String, null: false

      def greeting
        "hello"
      end
    end
  end
  let(:trusted_query) { "query Greeting { greeting }" }
  let(:untrusted_query) { "query Other { greeting __typename }" }
  let(:store) { Set[described_class.digest(trusted_query)] }
  let(:untrusted_calls) { [] }
  let(:on_untrusted) { ->(query, digest) { untrusted_calls << [query.operation_name, digest] } }

  def build_schema(**options)
    query_type = self.query_type
    Class.new(GraphQL::Schema) do
      query query_type
      use GraphQL::TrustedDocuments, **options
    end
  end

  it "has a version number" do
    expect(GraphQL::TrustedDocuments::VERSION).to eq "0.1.0"
  end

  describe "mode: :enforce" do
    let(:schema) { build_schema(mode: :enforce, store:, on_untrusted:) }

    it "runs a trusted document" do
      result = schema.execute(trusted_query)

      expect(result.to_h).to eq("data" => { "greeting" => "hello" })
    end

    it "runs a trusted document written with different whitespace and comments" do
      result = schema.execute("# greeting\nquery Greeting {\n  greeting,\n}\n")

      expect(result.to_h).to eq("data" => { "greeting" => "hello" })
    end

    it "rejects an untrusted document without running it" do
      result = schema.execute(untrusted_query)

      expect(result.to_h).to eq(
        "errors" => [
          {
            "message" => "This document is not in the trusted documents",
            "extensions" => { "code" => "UNTRUSTED_DOCUMENT" }
          }
        ]
      )
    end

    it "passes the query and the digest of an untrusted document to on_untrusted" do
      schema.execute(untrusted_query)

      expect(untrusted_calls).to eq [["Other", described_class.digest(untrusted_query)]]
    end

    it "does not call on_untrusted for a trusted document" do
      schema.execute(trusted_query)

      expect(untrusted_calls).to be_empty
    end

    it "checks each query of a multiplex on its own" do
      results = schema.multiplex([{ query: trusted_query }, { query: untrusted_query }])

      expect(results.map { |result| result.to_h.keys }).to eq [["data"], ["errors"]]
    end

    it "leaves a document that does not parse to graphql-ruby" do
      result = schema.execute("query {")

      expect(result.to_h["errors"].first["message"]).to start_with "Expected NAME"
      expect(untrusted_calls).to be_empty
    end

    it "raises when the store raises, so that nothing runs unchecked" do
      failing_store = Object.new
      def failing_store.include?(_digest)
        raise IOError, "store is down"
      end
      schema = build_schema(mode: :enforce, store: failing_store)

      expect { schema.execute(trusted_query) }.to raise_error(IOError, "store is down")
    end

    context "when on_untrusted raises a GraphQL::ExecutionError" do
      let(:schema) do
        build_schema(
          mode: :enforce,
          store:,
          on_untrusted: lambda { |query, digest|
            raise GraphQL::ExecutionError.new(
              "#{query.operation_name} is not allowed",
              extensions: { "code" => "FORBIDDEN_DOCUMENT", "digest" => digest }
            )
          }
        )
      end

      it "returns that error in place of the default one" do
        result = schema.execute(untrusted_query)

        expect(result.to_h).to eq(
          "errors" => [
            {
              "message" => "Other is not allowed",
              "extensions" => { "code" => "FORBIDDEN_DOCUMENT", "digest" => described_class.digest(untrusted_query) }
            }
          ]
        )
      end
    end

    it "raises when on_untrusted raises any other error" do
      schema = build_schema(mode: :enforce, store:, on_untrusted: ->(_query, _digest) { raise "reporter is down" })

      expect { schema.execute(untrusted_query) }.to raise_error(RuntimeError, "reporter is down")
    end

    context "when skip is given" do
      let(:unused_store) do
        Object.new.tap do |store|
          def store.include?(_digest)
            raise "the store must not be used"
          end
        end
      end
      let(:schema) do
        build_schema(mode: :enforce, store: unused_store, on_untrusted:, skip: ->(query) { query.context[:internal] })
      end

      it "runs an untrusted document without checking it when skip returns true" do
        result = schema.execute(untrusted_query, context: { internal: true })

        expect(result.to_h).to eq("data" => { "greeting" => "hello", "__typename" => "Query" })
        expect(untrusted_calls).to be_empty
      end

      it "checks the document when skip returns false" do
        expect { schema.execute(untrusted_query, context: { internal: false }) }
          .to raise_error(RuntimeError, "the store must not be used")
      end
    end
  end

  describe "mode: :report" do
    let(:schema) { build_schema(mode: :report, store:, on_untrusted:) }

    it "runs an untrusted document" do
      result = schema.execute(untrusted_query)

      expect(result.to_h).to eq("data" => { "greeting" => "hello", "__typename" => "Query" })
    end

    it "passes the query and the digest of an untrusted document to on_untrusted" do
      schema.execute(untrusted_query)

      expect(untrusted_calls).to eq [["Other", described_class.digest(untrusted_query)]]
    end

    it "does not call on_untrusted for a trusted document" do
      schema.execute(trusted_query)

      expect(untrusted_calls).to be_empty
    end

    it "rejects an untrusted document with the error on_untrusted raises" do
      schema = build_schema(
        mode: :report,
        store:,
        on_untrusted: ->(_query, _digest) { raise GraphQL::ExecutionError, "Not allowed yet" }
      )

      result = schema.execute(untrusted_query)

      expect(result.to_h).to eq("errors" => [{ "message" => "Not allowed yet" }])
    end

    it "raises when on_untrusted raises any other error" do
      schema = build_schema(mode: :report, store:, on_untrusted: ->(_query, _digest) { raise "reporter is down" })

      expect { schema.execute(untrusted_query) }.to raise_error(RuntimeError, "reporter is down")
    end

    it "raises when the store raises" do
      failing_store = Object.new
      def failing_store.include?(_digest)
        raise IOError, "store is down"
      end
      schema = build_schema(mode: :report, store: failing_store)

      expect { schema.execute(trusted_query) }.to raise_error(IOError, "store is down")
    end
  end

  describe "mode: :off" do
    it "runs an untrusted document without looking at the store" do
      unused_store = Object.new
      def unused_store.include?(_digest)
        raise "the store must not be used"
      end
      schema = build_schema(mode: :off, store: unused_store, on_untrusted:)

      result = schema.execute(untrusted_query)

      expect(result.to_h["data"]).to eq("greeting" => "hello", "__typename" => "Query")
      expect(untrusted_calls).to be_empty
    end
  end

  describe "configuration" do
    it "rejects an unknown mode" do
      expect { build_schema(mode: :reprot, store:) }.to raise_error(ArgumentError, /reprot/)
    end

    it "rejects a store without include?" do
      expect { build_schema(mode: :report, store: Object.new) }.to raise_error(ArgumentError, /include\?/)
    end

    it "rejects on_untrusted without call" do
      expect { build_schema(mode: :report, store:, on_untrusted: "log it") }
        .to raise_error(ArgumentError, /on_untrusted/)
    end

    it "rejects skip without call" do
      expect { build_schema(mode: :report, store:, skip: true) }
        .to raise_error(ArgumentError, "skip must respond to call")
    end
  end
end

# frozen_string_literal: true

RSpec.describe GraphQL::TrustedDocuments, ".digest" do
  it "returns a lowercase hex SHA-256" do
    expect(described_class.digest("query Greeting { greeting }")).to match(/\A[0-9a-f]{64}\z/)
  end

  it "ignores whitespace, comments and commas" do
    expect(described_class.digest("query Greeting{greeting}")).to eq described_class.digest(<<~GRAPHQL)
      # Say hello
      query Greeting {
        greeting,
      }
    GRAPHQL
  end

  it "ignores the order of definitions" do
    operation = "query Greeting { ...GreetingFields }"
    fragment = "fragment GreetingFields on Query { greeting }"

    expect(described_class.digest("#{operation} #{fragment}")).to eq described_class.digest("#{fragment} #{operation}")
  end

  it "differs when the selections differ" do
    expect(described_class.digest("query Greeting { greeting }"))
      .not_to eq described_class.digest("query Greeting { greeting __typename }")
  end

  it "differs when the operation name differs" do
    expect(described_class.digest("query Greeting { greeting }"))
      .not_to eq described_class.digest("query Hello { greeting }")
  end

  it "accepts a parsed document" do
    expect(described_class.digest(GraphQL.parse("query Greeting { greeting }")))
      .to eq described_class.digest("query Greeting { greeting }")
  end

  it "raises GraphQL::ParseError for a document that does not parse" do
    expect { described_class.digest("query {") }.to raise_error(GraphQL::ParseError)
  end
end

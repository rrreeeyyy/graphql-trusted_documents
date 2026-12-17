# graphql-trusted_documents

A [graphql-ruby](https://graphql-ruby.org/) plugin that reports or rejects GraphQL documents that are not in your list of [trusted documents](https://graphql.org/learn/security/#trusted-documents).

Trusted documents are the documents your own clients send, decided when the clients are built. Accepting only those keeps arbitrary queries, such as deeply nested ones, away from your schema.

This is not automatic persisted queries (APQ). APQ registers any document a client sends, so it does not protect anything.

## Installation

```ruby
gem "graphql-trusted_documents"
```

## Usage

```ruby
class MySchema < GraphQL::Schema
  use GraphQL::TrustedDocuments,
    mode: :report,
    store: GraphQL::TrustedDocuments::ManifestStore.load("persisted-query-manifest.json"),
    on_untrusted: ->(query, digest) { Rails.logger.warn("untrusted document #{digest} (#{query.operation_name})") }
end
```

### Options

- `mode:` (required)
    - `:off` checks nothing
    - `:report` calls `on_untrusted` and runs the document
    - `:enforce` calls `on_untrusted` and returns an error in place of running the document
- `store:` (required): an object whose `include?(digest)` says whether a digest is trusted, such as a `Set` of digests or a `ManifestStore`
- `skip:`: `->(query) { ... }`, returning true to leave the query unchecked, in any mode
    - For example, `->(query) { query.context[:current_user]&.staff? }` lets your staff send any document
    - The store is not looked up and `on_untrusted` is not called for a skipped query
- `on_untrusted:`: `->(query, digest) { ... }`, called for each untrusted document, for example to log it

Errors raised by `skip`, the store or `on_untrusted` are not rescued, so that nothing runs unchecked.

In `:enforce` mode an untrusted document gets this response:

```json
{
  "errors": [
    {
      "message": "This document is not in the trusted documents",
      "extensions": { "code": "UNTRUSTED_DOCUMENT" }
    }
  ]
}
```

A document that does not parse is left to graphql-ruby, which returns its own error.

### Changing the error, or rejecting some documents early

Raise a `GraphQL::ExecutionError` from `on_untrusted` to reject the document with that error. It works in any mode, as a resolver's `GraphQL::ExecutionError` does.

```ruby
use GraphQL::TrustedDocuments,
  mode: :report,
  store: store,
  on_untrusted: lambda { |query, digest|
    Rails.logger.warn("untrusted document #{digest}")
    if query.context[:current_organization]&.enforce_trusted_documents?
      raise GraphQL::ExecutionError.new("Not allowed", extensions: { "code" => "FORBIDDEN_DOCUMENT" })
    end
  }
```

Use `mode:` to turn rejection on and off. Raising is for a custom error, or for rejecting some documents before you switch to `:enforce`.

### Digests

`GraphQL::TrustedDocuments.digest(document)` returns the SHA-256 of the document as printed by graphql-ruby, with its definitions sorted by kind and name. Whitespace, comments, commas and the order of definitions do not change it.

Your own store can keep these digests, for example in a database table that your clients' deploy jobs register their documents into.

### Apollo persisted query manifests

`ManifestStore` reads the manifests made by [`@apollo/generate-persisted-query-manifest`](https://www.npmjs.com/package/@apollo/generate-persisted-query-manifest).

```ruby
GraphQL::TrustedDocuments::ManifestStore.load("web.json", "ios.json")
```

It computes the digests from each operation's `body`. It does not use Apollo's operation `id`, which is the SHA-256 of the body as printed by graphql-js.

### Picking up new documents without a restart

When your clients deploy on their own schedule, they can add their manifests somewhere your server reads, such as a private S3 bucket. `ReloadingStore` loads them with a block, and loads them again when it sees an unknown digest.

```ruby
store = GraphQL::TrustedDocuments::ReloadingStore.new(
  min_interval: 10,
  on_load_error: ->(error) { Sentry.capture_exception(error) }
) do
  GraphQL::TrustedDocuments::ManifestStore.new(*fetch_manifests_from_your_bucket)
end
```

- It loads on the first lookup, not when it is built
- It waits `min_interval` seconds between loads, so a flood of unknown digests cannot make it load over and over
- When the block raises, it keeps the documents it loaded before, or none if it has never loaded
    - With `on_load_error:`, the error goes to it and lookups go on
    - Without it, the error is raised

## Limitations

- The client still sends the whole document. Requests that send only a hash (`extensions.persistedQuery`) are not supported yet.
- Trusted documents do not limit the variables of a trusted document, such as a large page size. Limit those in your schema.

## Development

```bash
bin/setup
bundle exec rake
```

## License

The gem is available as open source under the terms of the [MIT License](LICENSE).

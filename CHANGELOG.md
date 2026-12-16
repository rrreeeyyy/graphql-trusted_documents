## [Unreleased]

- Add the `GraphQL::TrustedDocuments` schema plugin with the `off`, `report` and `enforce` modes
- Raising a `GraphQL::ExecutionError` from `on_untrusted` rejects the document with that error
- Add `GraphQL::TrustedDocuments.digest`
- Add `GraphQL::TrustedDocuments::ManifestStore` for Apollo persisted query manifests

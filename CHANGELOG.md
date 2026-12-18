## [Unreleased]

## [0.1.0] - 2026-12-19

- Add the `GraphQL::TrustedDocuments` schema plugin with the `off`, `report` and `enforce` modes
- Add the `skip:` option, which leaves a query unchecked in any mode
- Raising a `GraphQL::ExecutionError` from `on_untrusted` rejects the document with that error
- Add `GraphQL::TrustedDocuments.digest`
- Add `GraphQL::TrustedDocuments::ManifestStore` for Apollo persisted query manifests
- Add `GraphQL::TrustedDocuments::ReloadingStore`, which loads the documents again when it sees an unknown digest
    - With `on_load_error:`, a failed load goes to it and the documents loaded before are kept

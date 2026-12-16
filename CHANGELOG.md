## [Unreleased]

- Add the `GraphQL::TrustedDocuments` schema plugin with the `off`, `report` and `enforce` modes
- Add `GraphQL::TrustedDocuments.digest`
- Add `GraphQL::TrustedDocuments::ManifestStore` for Apollo persisted query manifests
- Add `GraphQL::TrustedDocuments::ReloadingStore`, which loads the documents again when it sees an unknown digest

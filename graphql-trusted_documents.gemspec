# frozen_string_literal: true

require_relative "lib/graphql/trusted_documents/version"

Gem::Specification.new do |spec|
  spec.name = "graphql-trusted_documents"
  spec.version = GraphQL::TrustedDocuments::VERSION
  spec.authors = ["rrreeeyyy"]

  spec.summary = "Trusted documents (a persisted query allowlist) for graphql-ruby"
  spec.description = "A graphql-ruby plugin that reports or rejects GraphQL documents " \
                     "that are not in your list of trusted documents."
  spec.homepage = "https://github.com/rrreeeyyy/graphql-trusted_documents"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3.0"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .rspec spec/ .github/ .rubocop.yml])
    end
  end
  spec.require_paths = ["lib"]

  spec.add_dependency "graphql", ">= 2.6", "< 3"
end

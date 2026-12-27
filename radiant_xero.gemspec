require_relative "lib/radiant_xero/version"

Gem::Specification.new do |spec|
  spec.name        = "radiant_xero"
  spec.version     = RadiantXero::VERSION
  spec.authors     = [ "Dean Satchell", "Robert Guthrie", "Craig Ambrose", "Benny Degezelle" ]
  spec.homepage    = "https://github.com/dsatch/radiant-xero"
  spec.summary     = "Xero invoicing for the Radiant membership manager."
  spec.description = "Sends the membership manager's orders to Xero as invoices, and marks them paid from " \
                     "the payments recorded in Xero. Descended from the NZFFA membership extension."
  spec.license     = "MIT"

  spec.required_ruby_version = ">= 3.3"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db,lib}/**/*", "LICENSE", "README.md"]
  end

  spec.add_dependency "radiant_membership_manager"
  spec.add_dependency "xero-ruby", "~> 20.0"
end

require_relative "lib/radiant_page_reader_group_permissions/version"

Gem::Specification.new do |spec|
  spec.name        = "radiant_page_reader_group_permissions"
  spec.version     = RadiantPageReaderGroupPermissions::VERSION
  spec.authors     = [ "Matt Freels", "Nikos Dimitrakopoulos", "Jim Gay", "Matthew Bass", "Andrew vonderLuft", "Craig Ambrose", "Dean Satchell" ]
  spec.homepage    = "https://github.com/dsatch/radiant-page_reader_group_permissions-extension"
  spec.summary     = "Limits page editing in Radiant CMS to a user's reader groups."
  spec.description = "Pages can belong to a reader group, whose members can edit them and the pages below them, on Rails 8."

  spec.required_ruby_version = ">= 3.3"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage

  spec.add_dependency "radiant_reader"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db}/**/*", "lib/radiant_page_reader_group_permissions.rb", "lib/radiant_page_reader_group_permissions/**/*", "README.md"]
  end
end

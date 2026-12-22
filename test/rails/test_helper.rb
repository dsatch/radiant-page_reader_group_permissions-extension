# Boots Radiant, from the radiant gem, with this extension and the reader
# loaded, on an empty database in a temporary folder.
require "tmpdir"
require "fileutils"
ENV["RAILS_ENV"] = "test"
database_dir = Dir.mktmpdir("radiant_page_reader_group_permissions_test")
at_exit { FileUtils.remove_entry(database_dir) }
ENV["DATABASE_URL"] = "sqlite3:#{database_dir}/test.sqlite3"

radiant = Gem.loaded_specs.fetch("radiant").full_gem_path
require File.join(radiant, "config/environment")

# Radiant's tables, then each extension's (see the reader's test helper).
ActiveRecord.maintain_test_schema = false
ActiveRecord::Schema.verbose = false
ActiveRecord::Migration.verbose = false
load File.join(radiant, "db/schema.rb")
schema_migrations = ActiveRecord::SchemaMigration.new(ActiveRecord::Base.connection_pool)
[RadiantReader::Engine, RadiantClipped::Engine, RadiantPageReaderGroupPermissions::Engine].each do |engine|
  migrations = ActiveRecord::MigrationContext.new(engine.root.join("db/migrate").to_s)
  migrations.migrations.each { schema_migrations.delete_version(_1.version.to_s) }
  migrations.migrate
end
Page.reset_column_information

# Uploaded files go in the temporary folder too, not in the radiant gem's.
ActiveStorage::Blob.services = ActiveStorage::Service::Registry.new({ test: { service: "Disk", root: "#{database_dir}/storage" } })
ActiveStorage::Blob.service = ActiveStorage::Blob.services.fetch(:test)

require "rails/test_help"

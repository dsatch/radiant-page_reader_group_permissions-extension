# The group a page belongs to. A site moving from the old extension already
# has the column. The old migration also made a groups table (the reader
# extension's now), a groups_users table nothing used, and a "Site Editors"
# group owning the home page, which nobody was in; none are made here.
class AddOwningGroupToPages < ActiveRecord::Migration[8.0]
  def change
    add_column :pages, :group_id, :integer, if_not_exists: true
  end
end

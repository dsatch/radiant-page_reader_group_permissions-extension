module RadiantPageReaderGroupPermissions
  # In the assets extension's helper: what a limited user inserts in a page is
  # HTML, as they can't use Radius tags.
  module AssetsWithoutTags
    def insert_asset_tags? = super && !!(current_user&.admin? || current_user&.designer?)
  end
end

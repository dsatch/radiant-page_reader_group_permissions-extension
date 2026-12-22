module RadiantPageReaderGroupPermissions
  # The reader group a page belongs to, whose members may edit it (the old
  # PageModelExtensions). Kept in the old pages.group_id column.
  #
  # The association was called group, which took the place of the reader
  # extension's own page.group (the one group allowed to see the page). It's
  # owning_group here, so who may see a page and who may edit it stay apart.
  module OwnedPage
    extend ActiveSupport::Concern

    included do
      belongs_to :owning_group, class_name: "RadiantReader::Group", foreign_key: :group_id, optional: true
    end

    def owning_group_name = owning_group&.name.to_s

    # Whether a reader may edit the page: they're in its group, or in the
    # group of any page above it, as before.
    def editable_by_reader?(reader)
      return false unless reader

      ids = reader.group_ids
      [self, *ancestors].any? { |page| page.group_id && ids.include?(page.group_id) }
    end
  end
end

module RadiantPageReaderGroupPermissions
  # Page Copy's screen, when that extension is installed. A limited user can
  # copy the pages they can edit, to under a page they can edit.
  module CopyLimits
    extend ActiveSupport::Concern
    include LimitedUser

    prepended { before_action :require_copy_group }

    private

    def require_copy_group
      return unless limited_user?

      pages = [@page]
      pages << ::Page.find_by(id: params[:parent_id]) if params[:parent_id].present?
      deny_page_change unless pages.all? { _1&.editable_by_reader?(copying_reader) }
    end

    def destinations
      return super unless limited_user?

      ids = copying_reader ? copying_reader.group_ids : []
      @limited_destinations ||= tree(::Page.where(group_id: ids).reject { |page| page.ancestors.any? { ids.include?(_1.group_id) } })
    end

    def copying_reader = (@copying_reader ||= RadiantReader::Reader.for_user(current_user))
  end
end

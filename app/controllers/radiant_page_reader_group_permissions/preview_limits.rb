module RadiantPageReaderGroupPermissions
  # A preview draws the page as it's filled in, so it has the same limits as
  # saving it. Radiant makes the page from the form as it draws it, which is
  # the place to look. Prepended, as that's a method of the controller's own.
  module PreviewLimits
    private

    def process_with_exception(page)
      message = preview_denied(page) if limited_user?
      return super unless message

      render plain: message, status: :forbidden
      @performed_render = true
      raise ::Admin::PagesController::PreviewStop
    end

    def preview_denied(page)
      reader = RadiantReader::Reader.for_user(current_user)
      # As saved, not as the form has it, and the page it would go under.
      pages = [::Page.find_by(id: page.id), (page.parent if page.new_record? || page.parent_id_changed?)].compact
      return t("radiant_page_reader_group_permissions.denied") unless pages.any? && pages.all? { _1.editable_by_reader?(reader) }

      page.fix_radius_tags!
      page.valid?
      page.errors[:radius_tags].first
    end
  end
end

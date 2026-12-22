module RadiantPageReaderGroupPermissions
  # What the page, page part and page field checks share.
  module LimitedUser
    extend ActiveSupport::Concern

    private

    # Administrators and designers can edit every page, as before.
    def limited_user? = !(current_user.admin? || current_user.designer?)

    def deny_page_change
      message = t("radiant_page_reader_group_permissions.denied")
      # The page tree shows the text when a dragged page is refused.
      return render(plain: message, status: :forbidden) if request.xhr?

      respond_to do |format|
        format.html do
          flash[:error] = message
          redirect_to url_from(request.referer) || admin_pages_path, status: :see_other
        end
        format.any { head :forbidden }
      end
    end
  end
end

module RadiantPageReaderGroupPermissions
  # Keeps limited users out of the assets extension's Assets tab, where they
  # could change or remove files other pages use (Dean, 22 December 2026).
  # On a page's own form they can still choose, upload, attach and detach
  # assets: those requests are the only ones let through.
  module AssetLimits
    extend ActiveSupport::Concern
    include LimitedUser

    included do
      # First, so a refused request doesn't look anything up.
      prepend_before_action :require_page_form
      # Radiant shows a tab to users who can open it.
      singleton_class.prepend(Tab)
    end

    module Tab
      def user_has_access_to_action?(user, action) = super && !!(user.admin? || user.designer?)
    end

    private

    def require_page_form
      return if current_user.nil? || !limited_user? || from_page_form?

      deny_assets
    end

    def from_page_form?
      (action_name == "index" && request.xhr? && params[:picking].present?) ||
        (action_name == "create" && params[:for_attachment].present?)
    end

    def deny_assets
      message = t("radiant_page_reader_group_permissions.assets_denied")
      return render(plain: message, status: :forbidden) if request.xhr?

      flash[:error] = message
      redirect_to admin_pages_path, status: :see_other
    end
  end
end

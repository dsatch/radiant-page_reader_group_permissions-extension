module RadiantPageReaderGroupPermissions
  module Admin
    # Makes a Radiant user for a reader, from the reader's edit page (the
    # old Admin::ReadersController#build_user): their email address is the
    # login, and the user is neither an administrator nor a designer.
    class BackendLoginsController < ::ApplicationController
      include RadiantReader::AdminPages

      def create
        reader = RadiantReader::Reader.find(params[:id])
        if reader.user
          flash[:notice] = t("radiant_page_reader_group_permissions.has_login", login: reader.user.login)
        else
          user = BackendLogin.create(reader)
          if user.persisted?
            flash[:notice] = t("radiant_page_reader_group_permissions.created_user", login: user.login)
          else
            flash[:error] = user.errors.full_messages.to_sentence
          end
        end
        redirect_to edit_admin_reader_path(reader), status: :see_other
      end
    end
  end
end

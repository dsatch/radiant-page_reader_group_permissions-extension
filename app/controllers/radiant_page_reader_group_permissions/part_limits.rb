module RadiantPageReaderGroupPermissions
  # Radiant 8 answers requests to change a page part or field by its own
  # id, without its page. The page form uses only create, which draws a new
  # part or field without saving it, so that's all a limited user gets.
  module PartLimits
    extend ActiveSupport::Concern
    include LimitedUser

    included do
      before_action(except: :create) { deny_page_change if limited_user? }
    end
  end
end

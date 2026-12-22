module RadiantPageReaderGroupPermissions
  # The check on changing pages (the old PageControllerExtensions), added to
  # Radiant's page controller. The old one covered new, edit, create,
  # update, remove and destroy; move and position are Radiant 8's.
  #
  # Every page a request changes is checked: the page itself, and the page
  # it would be put under, if that's another one.
  module PageLimits
    extend ActiveSupport::Concern
    include LimitedUser

    included do
      before_action :keep_owning_group
      before_action :require_page_group, only: %i[new create edit update remove destroy move position]
      before_action :fix_radius_tags, only: %i[create update]
      prepend PreviewLimits
    end

    private

    # Only an administrator sets a page's group, as before: anyone else's
    # is ignored.
    def keep_owning_group
      page_attributes&.delete(:group_id) unless current_user.admin?
    end

    def require_page_group
      return unless limited_user?

      reader = RadiantReader::Reader.for_user(current_user)
      pages = params[:id] ? changed_pages : [params[:page_id], params[:parent_id], page_attributes&.dig(:parent_id)].compact_blank.map { page_at(_1) }
      return deny_page_change unless pages.any? && pages.all? { |page| page&.editable_by_reader?(reader) }

      keep_to_page(page_attributes) if page_attributes
    end

    # The page, and its new parent when the request gives another. The page
    # form always sends the parent it has. Nil for a missing page.
    def changed_pages
      page = ::Page.find(params[:id])
      parents = [params[:parent_id].presence]
      parents << page_attributes[:parent_id].to_s if page_attributes&.key?(:parent_id)
      [page, *parents.compact.reject { _1.to_s == page.parent_id.to_s }.map { page_at(_1) }]
    end

    # Limited users can't add or change Radius tags (FixedRadiusTags).
    def fix_radius_tags
      model.fix_radius_tags! if limited_user?
    end

    def page_at(id) = ::Page.find_by(id:)

    # Radiant saves whatever the page form sends, so attributes that could
    # reach another page's records are left out: ids, and lists of ids
    # (such as child_ids or part_ids), apart from the reader extension's
    # group_ids, the groups that may see the page.
    def keep_to_page(attributes)
      attributes.delete(:id)
      attributes.keys.each { |key| attributes.delete(key) if key.end_with?("_ids") && key != "group_ids" }
      %i[parts_attributes fields_attributes].each { |name| each_record(attributes[name]) { _1.delete(:page_id) } }
    end

    def each_record(records, &)
      list = records.is_a?(Array) ? records : (records&.keys || []).map { records[_1] }
      list.grep(ActionController::Parameters).each(&)
    end

    def page_attributes = (params[:page] if params[:page].is_a?(ActionController::Parameters))
  end
end

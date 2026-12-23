require "radiant/extension"

module RadiantPageReaderGroupPermissions
  # Page Reader Group Permissions as a Radiant extension (Rails engine): a
  # page can belong to a reader group, and a Radiant user who is neither
  # an administrator nor a designer can change only the pages belonging to
  # their reader's groups, and the pages below them.
  class Engine < Rails::Engine
    include Radiant::Extension

    extension_name "Page Reader Group Permissions"
    description    "Limits which pages a user can edit to those belonging " \
                   "to their reader groups."
    version        RadiantPageReaderGroupPermissions::VERSION
    url            "https://github.com/dsatch/radiant-page_reader_group_permissions-extension"

    # Where the extension reaches into Radiant's and the reader's classes:
    # - ::Page gains its owning group (OwnedPage), and keeps its Radius tags
    #   as they are for limited users (FixedRadiusTags);
    # - Radiant's page, page part and page field controllers check it
    #   (PageLimits, PartLimits), and the assets extension's its tab
    #   (AssetLimits) and Page Copy its screen (CopyLimits);
    # - the page form, page tree and the reader's edit page show it.
    initializer "radiant_page_reader_group_permissions.routes" do |app|
      app.routes.prepend do
        post "admin/readers/:id/build_user", to: "radiant_page_reader_group_permissions/admin/backend_logins#create",
                                             as: :build_admin_reader_user
      end
    end

    config.to_prepare do
      ::Page.include(OwnedPage) unless ::Page < OwnedPage
      ::Page.include(FixedRadiusTags) unless ::Page < FixedRadiusTags
      ::Admin::PagesController.include(PageLimits) unless ::Admin::PagesController < PageLimits
      [::Admin::PagePartsController, ::Admin::PageFieldsController].each do |controller|
        controller.include(PartLimits) unless controller < PartLimits
      end
      Engine.limit_assets if defined?(::RadiantClipped::Engine)
      Engine.limit_copies if defined?(::RadiantPageCopy::Engine)
      Engine.add_admin_regions
    end

    # The Assets tab, when the assets extension is installed (AssetLimits).
    def self.limit_assets
      controller = ::RadiantClipped::Admin::AssetsController
      controller.include(AssetLimits) unless controller < AssetLimits
      helper = ::RadiantClipped::AssetsHelper
      helper.prepend(AssetsWithoutTags) unless helper < AssetsWithoutTags
    end

    def self.limit_copies
      controller = ::RadiantPageCopy::Admin::CopiesController
      controller.prepend(CopyLimits) unless controller < CopyLimits
    end

    VIEWS = "radiant_page_reader_group_permissions/admin".freeze
    ADMIN_REGIONS = [
      [:page, :edit, :form_top, "#{VIEWS}/pages/radius_tags", {}],
      [:page, :edit, :form, "#{VIEWS}/pages/owning_group", {}],
      [:page, :index, :sitemap_head, "#{VIEWS}/pages/group_column_header", { before: "actions_column_header" }],
      [:page, :index, :node, "#{VIEWS}/pages/group_column", { before: "actions_column" }],
      [:reader, :edit, :form, "#{VIEWS}/readers/backend_login", { after: "edit_notes" }]
    ].freeze

    def self.add_admin_regions(admin = ::Radiant::AdminUI.instance)
      RadiantReader::Regions.install(admin)
      ADMIN_REGIONS.each do |set, view, region, partial, options|
        regions = admin.public_send(set).public_send(view)
        regions.add(region, partial, options) unless regions[region].include?(partial)
      end
    end
  end
end

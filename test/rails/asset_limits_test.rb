require "rails/test_helper"

# Branch admins, who can edit only their group's pages, use assets on those
# pages but can't open the Assets tab.
class AssetLimitsTest < ActionDispatch::IntegrationTest
  AJAX = { "X-Requested-With" => "XMLHttpRequest" }.freeze

  setup do
    @admin, @designer = user("admin", admin: true), user("designer", designer: true)
    @ed = user("editor")
    group = RadiantReader::Group.create!(name: "Northland")
    group.admit(RadiantReader::Reader.for_user(@ed))
    home = Page.create!(title: "Home", slug: "/", breadcrumb: "Home", status_id: 100)
    @branch = Page.create!(title: "Northland", slug: "northland", breadcrumb: "Northland", status_id: 100, parent: home, group_id: group.id)
    @other = Page.create!(title: "Other", slug: "other", breadcrumb: "Other", status_id: 100, parent: home)
    @asset = RadiantClipped::Asset.create!(upload: file, title: "Kauri")
  end

  def user(login, **roles)
    User.create!(name: login.capitalize, login:, email: "#{login}@example.nz", password: "password", password_confirmation: "password", **roles)
  end

  def file(name = "notes.txt")
    path = File.join(File.dirname(ActiveRecord::Base.connection_db_config.database), name)
    File.write(path, "Hello")
    Rack::Test::UploadedFile.new(path, "text/plain")
  end

  def sign_in(user) = post("/admin/login", params: { username_or_email: user.login, password: "password" })

  test "the tab is hidden from limited users, and closed to them" do
    sign_in @ed
    get "/admin/pages"
    assert_select "#navigation a", text: "Assets", count: 0
    path = "/admin/assets/#{@asset.id}"
    [[:get, "/admin/assets"], [:get, "/admin/assets?picking=1"], [:get, "/admin/assets/new"], [:get, "#{path}/edit"], [:get, "#{path}/remove"],
     [:put, path, { asset: { title: "Mine", upload: file("mine.txt") } }], [:put, "#{path}/refresh"], [:delete, path],
     [:put, "#{path}?picking=1&for_attachment=1", { asset: { title: "Mine" } }],
     [:post, "/admin/assets", { asset: { files: [file] } }]].each do |verb, address, params|
      public_send(verb, address, params:)
      assert_redirected_to "/admin/pages", "#{verb} #{address}"
      assert_match "not open the Assets tab", flash[:error]
    end
    [[:get, "/admin/assets"], [:delete, "#{path}?picking=1"]].each do |verb, address|
      public_send(verb, address, headers: AJAX)
      assert_response :forbidden
    end
    assert_equal [["Kauri", "notes.txt"]], RadiantClipped::Asset.pluck(:title, :asset_file_name)
  end

  test "limited users add and remove assets on their own pages" do
    sign_in @ed
    get "/admin/pages/#{@branch.id}/edit"
    assert_select "#attachment_list"
    get "/admin/assets", params: { picking: 1 }, headers: AJAX
    assert_select ".asset .title", "Kauri"
    assert_select "a[href*='/admin/assets/']", 0
    get "/admin/page_attachments/new", params: { asset_id: @asset.id }
    assert_response :success
    post "/admin/assets", params: { for_attachment: 1, asset: { files: [file("new.txt")] } }, headers: AJAX
    assert_select "li.asset .title", "new"
    save = ->(page, fields) { put "/admin/pages/#{page.id}", params: { page: { page_attachments_attributes: { "0" => fields } } } }
    save.(@branch, { asset_id: @asset.id, position: 1 })
    assert_equal [@asset], @branch.reload.assets.to_a
    save.(@branch, { id: @branch.page_attachments.first.id, _destroy: "1" })
    assert_empty @branch.reload.assets
    assert RadiantClipped::Asset.exists?(@asset.id), "detached, not deleted"
    save.(@other, { asset_id: @asset.id, position: 1 })
    assert_empty @other.reload.assets
  end

  test "administrators and designers keep the tab" do
    [@admin, @designer].each do |user|
      sign_in user
      get "/admin/pages"
      assert_select "#navigation a[href='/admin/assets']", "Assets"
      get "/admin/assets/#{@asset.id}/edit"
      assert_response :success
      get "/admin/logout"
    end
  end

  test "someone signed out is asked to sign in" do
    get "/admin/assets"
    assert_redirected_to "/admin/login"
  end
end

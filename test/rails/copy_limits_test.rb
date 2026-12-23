require "rails/test_helper"

# Page Copy's screen for someone who can only edit their group's pages.
class CopyLimitsTest < ActionDispatch::IntegrationTest
  DENIED = "You must have group privileges to perform this action."

  setup do
    ed = user("editor")
    north = RadiantReader::Group.create!(name: "Northland")
    north.admit(RadiantReader::Reader.for_user(ed))
    @home = page("Home", nil, slug: "/")
    @branch = page("Northland", @home, group_id: north.id)
    @news = page("News", @branch)
    @own_news = page("Own news", @news, group_id: north.id)
    @other = page("Southland", @home, group_id: RadiantReader::Group.create!(name: "Southland").id)
    sign_in ed
  end

  def user(login, **roles)
    User.create!(name: login.capitalize, login:, email: "#{login}@example.nz", password: "password", password_confirmation: "password", **roles)
  end

  def page(title, parent, slug: title.parameterize, **attributes)
    Page.create!(title:, slug:, breadcrumb: title, status_id: 100, parent:, **attributes)
  end

  def sign_in(user) = post("/admin/login", params: { username_or_email: user.login, password: "password" })
  def copy(page, to:) = post("/admin/pages/#{page.id}/copy", params: { parent_id: to, scope: "tree" })
  def offered = css_select("select[name=parent_id] option").map { _1.text.delete("\u00a0") }

  test "a limited user can copy their group's pages, to their group's pages" do
    get "/admin/pages/#{@news.id}/copy"
    assert_equal ["Northland", "News", "Own news"], offered, "each once"
    assert_difference(-> { @branch.children.count }) { copy(@news, to: @branch.id) }
  end

  test "a limited user can't copy other pages, or to other pages" do
    get "/admin/pages/#{@other.id}/copy"
    assert_response :see_other
    assert_equal DENIED, flash[:error]
    assert_no_difference -> { Page.count } do
      [[@other, @branch.id], [@home, @branch.id], [@news, @other.id], [@news, @home.id]].each do |page, to|
        copy(page, to:)
        assert_response :see_other
      end
      copy(@news, to: "0")
      assert_response :see_other
      copy(@news, to: "")
      assert_response :unprocessable_entity
    end
  end

  test "someone in no group can't copy anything, and an administrator can copy anything anywhere" do
    sign_in user("nobody")
    get "/admin/pages/#{@news.id}/copy"
    assert_response :see_other
    sign_in user("boss", admin: true)
    get "/admin/pages/#{@other.id}/copy"
    assert_equal ["Home", "Northland", "News", "Own news", "Southland"], offered
    assert_difference(-> { Page.count }) { copy(@other, to: @branch.id) }
  end
end

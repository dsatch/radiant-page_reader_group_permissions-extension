require "rails/test_helper"

# Who can change which pages. Northland's page belongs to the Northland
# group, with a page below it; Ed is in the group, with a backend login.
class PageLimitsTest < ActionDispatch::IntegrationTest
  DENIED = "You must have group privileges to perform this action."

  setup do
    @admin = user("admin", admin: true)
    @designer = user("designer", designer: true)
    @ed = user("editor")
    @north = RadiantReader::Group.create!(name: "Northland")
    @south = RadiantReader::Group.create!(name: "Southland")
    @north.admit(RadiantReader::Reader.for_user(@ed))
    @home = page("Home", nil, slug: "/")
    @branch = page("Northland", @home, group_id: @north.id)
    @news = page("News", @branch)
    @events = page("Events", @branch)
    @other = page("Southland", @home, group_id: @south.id)
    @other_news = page("Southland news", @other)
  end

  def user(login, **roles)
    User.create!(name: login.capitalize, login:, email: "#{login}@example.nz", password: "password",
                 password_confirmation: "password", **roles)
  end

  def page(title, parent, slug: title.parameterize, **attributes)
    Page.create!(title:, slug:, breadcrumb: title, status_id: 100, parent:, **attributes)
        .tap { _1.parts.create!(name: "body", content: "#{title} text") }
  end

  def sign_in(user)
    post "/admin/login", params: { username_or_email: user.login, password: "password" }
  end

  def assert_denied
    assert_response :see_other
    assert_equal DENIED, flash[:error]
    flash.clear
  end

  test "a limited user can open and save their group's page and the pages below it" do
    sign_in @ed
    [@branch, @news].each do |page|
      get "/admin/pages/#{page.id}/edit"
      assert_response :success
      part = page.parts.first
      patch "/admin/pages/#{page.id}", params: { page: { title: "New #{page.title}", parent_id: page.parent_id,
                                                         parts_attributes: { "0" => { id: part.id, content: "Changed" } } } }
      assert_redirected_to "/admin/pages"
      assert_nil flash[:error]
      assert_match(/\ANew /, page.reload.title)
      assert_equal "Changed", part.reload.content
    end
  end

  test "a limited user can't open, save, move or delete any other page" do
    sign_in @ed
    [@home, @other, @other_news].each do |page|
      %w[edit remove move].each do |action|
        get "/admin/pages/#{page.id}/#{action}"
        assert_denied
      end
      patch "/admin/pages/#{page.id}", params: { page: { title: "Changed" } }
      assert_denied
      patch "/admin/pages/#{page.id}/position", params: { parent_id: @branch.id }
      assert_denied
      delete "/admin/pages/#{page.id}"
      assert_denied
      assert_equal [page.title, page.parent_id], page.reload.then { [_1.title, _1.parent_id] }
    end
  end

  test "a limited user is sent back to the page they came from, never to another site" do
    sign_in @ed
    get "/admin/pages/#{@other.id}/edit", headers: { "HTTP_REFERER" => "http://www.example.com/admin/pages?x=1" }
    assert_redirected_to "http://www.example.com/admin/pages?x=1"
    get "/admin/pages/#{@other.id}/edit", headers: { "HTTP_REFERER" => "http://elsewhere.example/" }
    assert_redirected_to "/admin/pages"
  end

  test "a limited user can add pages below their group's pages only" do
    sign_in @ed
    attributes = { title: "Trip", slug: "trip", breadcrumb: "Trip", status_id: 1 }
    get "/admin/pages/#{@news.id}/children/new"
    assert_response :success
    post "/admin/pages/#{@news.id}/children", params: { page: attributes }
    assert_nil flash[:error]
    assert_equal @news.id, Page.find_by!(slug: "trip").parent_id

    assert_no_difference -> { Page.count } do
      get "/admin/pages/#{@other.id}/children/new"
      assert_denied
      get "/admin/pages/new"
      assert_denied
      post "/admin/pages/#{@other.id}/children", params: { page: attributes.merge(slug: "a") }
      assert_denied
      post "/admin/pages", params: { page: attributes.merge(slug: "b") }
      assert_denied
      # A page of theirs in the address, another in the form.
      post "/admin/pages/#{@news.id}/children", params: { page: attributes.merge(slug: "c", parent_id: @other.id) }
      assert_denied
    end
  end

  test "the new page form saves for a limited user as Radiant draws it" do
    sign_in @ed
    get "/admin/pages/#{@news.id}/children/new"
    form = css_select("form").find { _1.at_css("input[name='page[title]']") }
    parent = form.at_css("input[name='page[parent_id]']")["value"]
    post form["action"], params: { page: { title: "Trip", slug: "trip", breadcrumb: "Trip", status_id: 1, parent_id: parent } }
    assert_nil flash[:error]
    assert_equal @news.id, Page.find_by!(slug: "trip").parent_id
  end

  test "a limited user can delete a page below their group's page" do
    sign_in @ed
    delete "/admin/pages/#{@news.id}"
    assert_nil flash[:error]
    refute Page.exists?(@news.id)
  end

  test "a page can be moved only between the user's own pages" do
    sign_in @ed
    patch "/admin/pages/#{@events.id}/position", params: { parent_id: @news.id }
    assert_equal @news.id, @events.reload.parent_id

    patch "/admin/pages/#{@events.id}/position", params: { parent_id: @other.id }
    assert_denied
    patch "/admin/pages/#{@events.id}", params: { page: { title: "Events", parent_id: @other.id } }
    assert_denied
    patch "/admin/pages/#{@events.id}", params: { page: { title: "Events", parent_id: "" } }
    assert_denied
    assert_equal @news.id, @events.reload.parent_id
  end

  test "a page dragged where it can't go gets the reason as text" do
    sign_in @ed
    patch "/admin/pages/#{@events.id}/position", params: { parent_id: @other.id }, xhr: true
    assert_response :forbidden
    assert_equal DENIED, response.body
  end

  test "the page form can't reach another page's records" do
    sign_in @ed
    theirs, mine = @other.parts.first, @news.parts.first
    patch "/admin/pages/#{@news.id}", params: { page: {
      title: "News", child_ids: [@other.id], part_ids: [theirs.id],
      parts_attributes: [{ id: mine.id, content: "Mine", page_id: @other.id }]
    } }
    assert_equal @home.id, @other.reload.parent_id
    assert_equal @other.id, theirs.reload.page_id
    assert_equal [@news.id, "Mine"], mine.reload.then { [_1.page_id, _1.content] }
  end

  test "the page form's groups allowed to see the page still save" do
    sign_in @ed
    patch "/admin/pages/#{@news.id}", params: { page: { title: "News", group_ids: ["", @north.id] } }
    assert_equal [@north], @news.reload.groups.to_a
  end

  test "parts and fields can't be changed by their own addresses" do
    field = @other.fields.create!(name: "secretary_reader_id", content: "1")
    part = @other.parts.first
    sign_in @ed
    patch "/admin/page_parts/#{part.id}", params: { page_part: { content: "Changed" } }
    assert_denied
    delete "/admin/page_parts/#{part.id}"
    assert_denied
    patch "/admin/page_fields/#{field.id}", params: { page_field: { content: "2" } }
    assert_denied
    delete "/admin/page_fields/#{field.id}"
    assert_denied
    assert_equal ["Southland text", "1"], [part.reload.content, field.reload.content]
    # Drawing a new one on the page form still works.
    post "/admin/page_parts", params: { page_part: { name: "extra", content: "" }, index: 1 }
    assert_response :success
  end

  test "another group's page fields can't be changed or taken through the user's own page" do
    theirs = @other.fields.create!(name: "secretary_reader_id", content: "1")
    sign_in @ed
    [{ id: theirs.id, content: "2" }, { id: theirs.id, page_id: @branch.id, content: "2" }, { id: theirs.id, _destroy: "1" }].each do |field|
      [{ params: { page: { fields_attributes: { "0" => field } } } },
       { params: { page: { fields_attributes: [field] } }, as: :json }].each do |request|
        patch "/admin/pages/#{@branch.id}", **request
        assert_equal [@other.id, "1"], theirs.reload.then { [_1.page_id, _1.content] }, field.inspect
      end
    end
    patch "/admin/pages/#{@branch.id}", params: { page: { title: "Northland", field_ids: [theirs.id] } }
    patch "/admin/pages/#{@other.id}", params: { page: { fields_attributes: { "0" => { id: theirs.id, content: "2" } } } }
    assert_equal [@other.id, "1"], theirs.reload.then { [_1.page_id, _1.content] }
  end

  test "Radiant's r:field shows a field and can't change one, and a limited user can't use it" do
    theirs = @other.fields.create!(name: "secretary_reader_id", content: "1")
    tag = %(<r:find path="/southland"><r:field name="secretary_reader_id" content="2">2</r:field></r:find>)
    part = @branch.parts.first
    sign_in @ed
    patch "/admin/pages/#{@branch.id}", params: { page: { parts_attributes: { "0" => { id: part.id, content: tag } } } }
    assert_equal "Northland text", part.reload.content
    part.update!(content: tag)
    get "/northland"
    assert_equal "1", response.body.strip
    assert_equal "1", theirs.reload.content
  end

  test "an administrator and a designer can edit every page" do
    [@admin, @designer].each do |user|
      sign_in user
      get "/admin/pages/#{@other.id}/edit"
      assert_response :success
      patch "/admin/pages/#{@other.id}", params: { page: { title: "By #{user.login}" } }
      assert_equal "By #{user.login}", @other.reload.title
    end
  end

  test "only an administrator sets a page's group" do
    [@ed, @designer].each do |user|
      sign_in user
      get "/admin/pages/#{@news.id}/edit"
      assert_select "#page_group_id", 0
      patch "/admin/pages/#{@news.id}", params: { page: { title: "News", group_id: @south.id } }
      assert_nil @news.reload.group_id
    end
    sign_in @admin
    get "/admin/pages/#{@branch.id}/edit"
    assert_select "select#page_group_id[name='page[group_id]'] option[selected][value=?]", @north.id.to_s, "Northland"
    patch "/admin/pages/#{@news.id}", params: { page: { title: "News", group_id: @south.id } }
    assert_equal @south, @news.reload.owning_group
    patch "/admin/pages/#{@news.id}", params: { page: { title: "News", group_id: "" } }
    assert_nil @news.reload.owning_group
  end

  test "the page tree shows each page's group, grey unless you're in it" do
    sign_in @ed
    get "/admin/pages"
    assert_select "th.group", "Group"
    assert_select "tr#page_#{@branch.id} td.status", "Northland"
    assert_select "tr#page_#{@branch.id} td.status span[style]", 0
    assert_select "tr#page_#{@other.id} td.status span[style*='#ccc']", "Southland"
  end

  test "a page's own group and the groups that may see it are separate" do
    @other.groups << @north
    assert_equal @north, @other.group
    assert_equal @south, @other.owning_group
    refute @other.editable_by_reader?(RadiantReader::Reader.for_user(@ed))
    refute @branch.editable_by_reader?(nil)
  end
end

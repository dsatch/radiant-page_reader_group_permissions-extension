require "rails/test_helper"

# Limited users can't use Radius tags on the pages they edit.
class RadiusTagsTest < ActionDispatch::IntegrationTest
  MESSAGE = "only administrators and designers can add, change or remove Radius tags"

  setup do
    @admin, @designer, @ed = user("admin", admin: true), user("designer", designer: true), user("editor")
    group = RadiantReader::Group.create!(name: "Northland")
    group.admit(RadiantReader::Reader.for_user(@ed))
    @home = page("Home", nil, slug: "/")
    @branch = page("Northland", @home, group_id: group.id)
    @other = page("Members", @home, content: "Private text")
  end

  def user(login, **roles)
    User.create!(name: login.capitalize, login:, email: "#{login}@example.nz", password: "password", password_confirmation: "password", **roles)
  end

  def page(title, parent, slug: title.parameterize, content: "#{title} text", **attributes)
    Page.create!(title:, slug:, breadcrumb: title, status_id: 100, parent:, **attributes).tap { _1.parts.create!(name: "body", content:) }
  end

  def sign_in(user) = post("/admin/login", params: { username_or_email: user.login, password: "password" })

  def body(page = @branch) = page.parts.find_by!(name: "body")

  def save(content, page: @branch, **attributes)
    patch "/admin/pages/#{page.id}", params: { page: { title: page.title, parts_attributes: { "0" => { id: body(page).id, content: } }, **attributes } }
  end

  def preview(from:, **attributes)
    post "/admin/pages/preview", params: { page: { title: "P", slug: "p", breadcrumb: "P", **attributes } },
                                 headers: { "HTTP_REFERER" => "http://www.example.com/admin/pages/#{from}" }
  end

  test "a limited user can't add a tag, and keeps what they typed" do
    sign_in @ed
    ['<r:find path="/members"><r:content /></r:find>', "Hi <r:title/>", "</r:title>", %(<r:content\n part='x' />)].each do |content|
      save content
      assert_response :unprocessable_entity
      assert_select "p.radius_tags_error", /"body" part wasn't saved: #{MESSAGE}/
      assert_select "textarea", text: content
      assert_equal "Northland text", body.content
    end
  end

  test "nor in a new part or a new page" do
    sign_in @ed
    patch "/admin/pages/#{@branch.id}", params: { page: { title: "N", parts_attributes: { "1" => { name: "extra", content: "<r:title />" } } } }
    assert_response :unprocessable_entity
    assert_equal ["body"], @branch.reload.parts.map(&:name)
    attributes = { title: "Trip", slug: "trip", breadcrumb: "Trip", status_id: 1 }
    post "/admin/pages/#{@branch.id}/children", params: { page: { **attributes, parts_attributes: { "0" => { name: "body", content: "<r:title />" } } } }
    assert_response :unprocessable_entity
    assert_select "p.radius_tags_error", /#{MESSAGE}/
    post "/admin/pages/#{@branch.id}/children", params: { page: { **attributes, parts_attributes: { "0" => { name: "body", content: "At noon" } } } }
    assert_equal "At noon", body(Page.find_by!(slug: "trip")).content
  end

  test "the form can't switch the check off" do
    sign_in @ed
    save "<r:title />", radius_tags_fixed: false
    assert_equal "Northland text", body.content
  end

  test "tags already there stay, and the text around them can change" do
    body.update!(content: %(<p>Old</p>\n<r:snippet name="map" />\n<r:if_url matches="x">Yes</r:if_url>))
    sign_in @ed
    changed = %(<p>New &lt;r:title /&gt; a <r b</p>\r\n<r:snippet name="map" />\r\n<r:if_url matches="x">No</r:if_url>)
    save changed
    assert_response :see_other
    assert_equal changed, body.content
    [changed.sub("map", "secret"), changed.sub('<r:snippet name="map" />', ""), "#{changed}<r:snippet name=\"map\" />",
     changed.sub("<p>", '<r:snippet a="').sub("</p>", '">')].each do |content|
      save content
      assert_response :unprocessable_entity, content
      assert_equal changed, body.content
    end
  end

  test "a page's tags can't be taken from another page's part" do
    body(@other).update!(content: "<r:title />")
    sign_in @ed
    patch "/admin/pages/#{@branch.id}", params: { page: { parts_attributes: { "0" => { id: body(@other).id, content: "<r:title />" } } } }
    assert_equal ["Northland text"], @branch.reload.parts.map(&:content)
  end

  test "a preview has the same limits" do
    sign_in @ed
    preview from: "#{@branch.id}/edit", parts_attributes: { "0" => { id: body.id, content: "Changed text" } }
    assert_response :success
    preview from: "#{@branch.id}/edit", parts_attributes: { "0" => { id: body.id, content: '<r:find path="/members"><r:content /></r:find>' } }
    assert_response :forbidden
    assert_includes response.body, MESSAGE
    preview from: "#{@branch.id}/children/new", parts_attributes: { "0" => { name: "body", content: "<r:title />" } }
    assert_response :forbidden
    ["#{@other.id}/edit", "#{@home.id}/children/new", "#{@other.id}/edit?"].each do |from|
      preview from:, parent_id: @branch.id
      assert_equal 403, response.status, from.inspect
      assert_no_match "Private text", response.body
    end
    assert_equal "Northland text", body.content
  end

  test "administrators and designers use tags as before" do
    [@admin, @designer].each do |user|
      sign_in user
      get "/admin/pages/#{@branch.id}/edit"
      assert_select "style", text: /tag_reference_link_/, count: 0
      save "<r:title /> by #{user.login}"
      assert_response :see_other
      assert_equal "<r:title /> by #{user.login}", body.content
      preview from: "#{@branch.id}/edit", parts_attributes: { "0" => { id: body.id, content: "<r:title />" } }
      assert_response :success
    end
  end

  test "the list of tags is hidden, and assets are inserted as HTML" do
    Tempfile.create(["notes", ".txt"]) do |file|
      file.write("Hello") && file.flush
      RadiantClipped::Asset.create!(upload: Rack::Test::UploadedFile.new(file.path, "text/plain"), title: "Kauri")
    end
    { @ed => /\A<a /, @admin => /\A<r:asset:link / }.each do |user, inserted|
      sign_in user
      get "/admin/pages/#{@branch.id}/edit"
      assert_select "style", text: /tag_reference_link_/, count: user == @ed ? 1 : 0
      get "/admin/assets", params: { picking: 1 }, headers: { "X-Requested-With" => "XMLHttpRequest" }
      assert_match inserted, css_select("button[data-asset-action=insert]").first["data-radius"]
    end
  end
end

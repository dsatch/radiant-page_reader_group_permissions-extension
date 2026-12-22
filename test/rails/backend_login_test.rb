require "rails/test_helper"

# Making a Radiant user for a reader from the reader's edit page.
class BackendLoginTest < ActionDispatch::IntegrationTest
  setup do
    User.create!(name: "Admin", login: "admin", email: "admin@example.nz", password: "password",
                 password_confirmation: "password", admin: true)
    @ann = reader("ann@example.nz")
  end

  def reader(email)
    RadiantReader::Reader.create!(forename: "Ann", surname: "Smith", email:, password: "treefarm",
                                  password_confirmation: "treefarm", activated_at: Time.current)
  end

  def sign_in(login = "admin", password = "password")
    post "/admin/login", params: { username_or_email: login, password: }
  end

  test "an administrator makes a login, which has the reader's password and no role" do
    sign_in
    get "/admin/readers/#{@ann.id}/edit"
    assert_select "#backend_login a[data-turbo-method=post][href='/admin/readers/#{@ann.id}/build_user']", "create"
    post "/admin/readers/#{@ann.id}/build_user"
    assert_redirected_to "/admin/readers/#{@ann.id}/edit"
    assert_equal "Created user ann@example.nz", flash[:notice]
    user = @ann.reload.user
    assert_equal ["Ann Smith", "ann@example.nz", false, false], [user.name, user.login, user.admin?, user.designer?]
    assert user.authenticate("treefarm")

    RadiantReader::Group.create!(name: "Northland").admit(@ann)
    get "/admin/readers/#{@ann.id}/edit"
    assert_select "#backend_login p", /Yes\s+\(1 group\)/
    assert_select "#backend_login a", 0
  end

  test "a password in the old site's format is copied when the reader next signs in" do
    @ann.update_columns(password_salt: "salt", crypted_password: RadiantReader::Passwords.sha512("treefarm", "salt"))
    sign_in
    post "/admin/readers/#{@ann.id}/build_user"
    refute @ann.reload.user.authenticate("treefarm")
    assert @ann.valid_password?("treefarm")
    assert @ann.reload.user.authenticate("treefarm")
  end

  test "a login that can't be made says why" do
    long = reader("a.very.long.name.indeed.for.a.reader@example.co.nz")
    sign_in
    post "/admin/readers/#{long.id}/build_user"
    assert_match(/must not be longer than 40 characters/, flash[:error])
    assert_nil long.reload.user
  end

  test "asking twice keeps the first login" do
    sign_in
    2.times { post "/admin/readers/#{@ann.id}/build_user" }
    assert_equal "This reader already has a backend login: ann@example.nz", flash[:notice]
    assert_equal 1, User.where(login: "ann@example.nz").count
  end

  test "only an administrator can make one, by a form" do
    User.create!(name: "Ed", login: "editor", email: "ed@example.nz", password: "password", password_confirmation: "password")
    post "/admin/readers/#{@ann.id}/build_user"
    sign_in "editor"
    post "/admin/readers/#{@ann.id}/build_user"
    assert_nil @ann.reload.user
    get "/admin/readers/#{@ann.id}/build_user"
    assert_nil @ann.reload.user
  end

  test "a new reader has to be saved first" do
    sign_in
    get "/admin/readers/new"
    assert_select "#backend_login p", /You need to save this reader/
  end
end

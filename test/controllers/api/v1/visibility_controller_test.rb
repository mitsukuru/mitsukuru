require "test_helper"

class Api::V1::VisibilityControllerTest < ActionDispatch::IntegrationTest
  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  setup do
    @hidden = posts(:one)
    @hidden.update!(visibility: 'private')
  end

  test "本人だけの投稿は、他人の一覧・詳細・タグ・ユーザーページに出ない" do
    get '/api/v1/posts', headers: auth_headers(users(:two))
    ids = JSON.parse(response.body)['posts'].map { |p| p['id'] }
    assert_not_includes ids, @hidden.id
    assert_includes ids, posts(:two).id

    get "/api/v1/posts/#{@hidden.id}", headers: auth_headers(users(:two))
    assert_response :not_found

    get "/api/v1/posts/#{@hidden.id}"
    assert_response :not_found

    get "/api/v1/users/#{users(:one).id}", headers: auth_headers(users(:two))
    assert_response :success
    assert_no_match(/First product/, response.body)
  end

  test "本人は自分の非公開の投稿を見られる" do
    get "/api/v1/posts/#{@hidden.id}", headers: auth_headers(users(:one))
    assert_response :success

    get '/api/v1/posts', headers: auth_headers(users(:one))
    assert_includes JSON.parse(response.body)['posts'].map { |p| p['id'] }, @hidden.id
  end

  test "見られない投稿にはコメントもリアクションもできない" do
    post "/api/v1/posts/#{@hidden.id}/comments", params: { comment: { content: 'hi' } }, headers: auth_headers(users(:two))
    assert_response :not_found

    get '/api/v1/posts/reactions/batch', params: { post_ids: [@hidden.id, posts(:two).id] }, headers: auth_headers(users(:two))
    assert_response :success
    body = JSON.parse(response.body)
    assert_not_includes body['user_reactions'].keys, @hidden.id.to_s
    assert_not_includes (body['reactions'] || {}).keys, @hidden.id.to_s
  end

  test "一覧のコメント数は1回のクエリでまとめて数える" do
    Comment.create!(post: posts(:two), user: users(:one), content: 'nice')
    get '/api/v1/posts'
    assert_response :success
    two = JSON.parse(response.body)['posts'].find { |p| p['id'] == posts(:two).id }
    assert_equal posts(:two).comments.count, two['comments_count']
  end

  test "企業の人が実績を見ると閲覧が記録され、個人が見ても記録されない" do
    @hidden.update!(visibility: 'companies')
    recruiter = User.create!(email: 'r@example.com', name: 'r', account_type: 'company')
    Organization.create!(name: 'Example', slug: 'example').organization_memberships.create!(user: recruiter)

    assert_difference 'ContentView.count', 1 do
      get "/api/v1/posts/#{@hidden.id}", headers: auth_headers(recruiter)
    end
    assert_response :success

    assert_no_difference 'ContentView.count' do
      get "/api/v1/posts/#{posts(:two).id}", headers: auth_headers(users(:one))
    end
  end
end

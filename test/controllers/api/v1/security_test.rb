require "test_helper"

# なりすまし・情報漏えいを防ぐための回帰テスト
class Api::V1::SecurityTest < ActionDispatch::IntegrationTest
  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  test "ユーザー一覧にメールアドレスやトークンが含まれない" do
    get '/api/v1/users'
    assert_response :success

    body = response.body
    assert_not_includes body, users(:one).api_token
    assert_not_includes body, users(:one).email
    assert_not_includes body, 'crypted_password'

    first = JSON.parse(body)['users'].first
    assert_equal %w[id name remote_avatar_url].sort, first.keys.sort
  end

  test "ユーザー詳細のメールアドレスは本人にだけ返す" do
    get "/api/v1/users/#{users(:one).id}"
    assert_nil JSON.parse(response.body)['user']['email']

    get "/api/v1/users/#{users(:one).id}", headers: auth_headers(users(:one))
    assert_equal users(:one).email, JSON.parse(response.body)['user']['email']
  end

  test "未ログインでは user_data を付けても投稿できない" do
    assert_no_difference 'Post.count' do
      post '/api/v1/posts', params: {
        post: { title: 'x', description: 'y', body: 'z' },
        user_data: { id: users(:one).id }
      }
    end
    assert_response :unauthorized
  end

  test "トークンで認証したユーザー本人として投稿される" do
    assert_difference 'Post.count', 1 do
      post '/api/v1/posts',
           params: { post: { title: 'x', description: 'y', body: 'z' } },
           headers: auth_headers(users(:two))
    end
    assert_response :created
    assert_equal users(:two), Post.order(:id).last.user
  end

  test "javascript: のURLはリポジトリURLとして保存できない" do
    assert_no_difference 'Post.count' do
      post '/api/v1/posts',
           params: { post: { title: 'x', body: 'x', repository_url: 'javascript:alert(document.cookie)' } },
           headers: auth_headers(users(:one))
    end
    assert_response :unprocessable_entity

    patch "/api/v1/posts/#{posts(:one).id}",
          params: { post: { repository_url: 'javascript:alert(1)' } },
          headers: auth_headers(users(:one))
    assert_not_equal 'javascript:alert(1)', posts(:one).reload.repository_url
  end

  test "他人の投稿は更新も削除もできない" do
    patch "/api/v1/posts/#{posts(:one).id}",
          params: { post: { title: 'hijacked' } },
          headers: auth_headers(users(:two))
    assert_response :forbidden
    assert_equal 'First product', posts(:one).reload.title

    assert_no_difference 'Post.count' do
      delete "/api/v1/posts/#{posts(:one).id}", headers: auth_headers(users(:two))
    end
    assert_response :forbidden
  end

  test "画像以外のファイルは追加画像として受け付けない" do
    evil = fixture_file_upload('evil.html', 'text/html')

    assert_no_difference 'Post.count' do
      post '/api/v1/posts',
           params: { post: { title: 'x', description: 'y', body: 'z', additional_image_files: [evil] } },
           headers: auth_headers(users(:one))
    end
    assert_response :unprocessable_entity
  end

  test "追加画像はランダムなファイル名で保存される" do
    pixel = fixture_file_upload('pixel.png', 'image/png')

    post '/api/v1/posts',
         params: { post: { title: 'x', description: 'y', body: 'z', additional_image_files: [pixel] } },
         headers: auth_headers(users(:one))
    assert_response :created

    created = Post.order(:id).last
    path = created.additional_images.first
    assert_match %r{\A/uploads/post/additional_images/#{created.id}/[0-9a-f]{32}\.png\z}, path
  ensure
    FileUtils.rm_rf(Rails.root.join('public', 'uploads', 'post', 'additional_images', created.id.to_s)) if created
  end

  test "未ログインでは user_data を付けてもコメント・リアクションできない" do
    post "/api/v1/posts/#{posts(:one).id}/comments",
         params: { comment: { content: 'hi' }, user_data: { id: users(:one).id } }
    assert_response :unauthorized

    post "/api/v1/posts/#{posts(:one).id}/reactions/toggle",
         params: { emoji_name: 'thumbs_up', user_data: { id: users(:one).id } }
    assert_response :unauthorized
  end

  test "認証状態のAPIはGitHubアクセストークンを返さない" do
    get '/api/v1/auth/status', headers: auth_headers(users(:one))
    assert_response :success

    assert_not_includes response.body, authentications(:one).access_token
    json = JSON.parse(response.body)
    assert json['authenticated']
    assert json['github_connected']
  end

  test "オンボーディングは user_id を付けても未ログインでは使えない" do
    get '/api/v1/onboarding/repositories', params: { user_id: users(:one).id }
    assert_response :unauthorized

    post '/api/v1/onboarding/complete', params: { user_id: users(:one).id, repository: { name: 'x' } }
    assert_response :unauthorized
  end

  test "タグの作成・削除はログイン必須で、使用中のタグは削除できない" do
    delete "/api/v1/tags/#{tags(:unused).id}"
    assert_response :unauthorized

    delete "/api/v1/tags/#{tags(:one).id}", headers: auth_headers(users(:one))
    assert_response :unprocessable_entity

    delete "/api/v1/tags/#{tags(:unused).id}", headers: auth_headers(users(:one))
    assert_response :no_content
  end

  test "ログインコードは一度だけユーザー情報と交換できる" do
    code = LoginCode.issue_for(users(:one))

    post '/api/v1/auth/exchange', params: { code: code }
    assert_response :success
    assert_equal users(:one).api_token, JSON.parse(response.body)['user']['api_token']

    post '/api/v1/auth/exchange', params: { code: code }
    assert_response :unauthorized
  end

  test "ログアウトするとAPIトークンが無効になる" do
    old_token = users(:one).api_token
    post '/api/v1/auth/logout', headers: auth_headers(users(:one))
    assert_response :success
    assert_not_equal old_token, users(:one).reload.api_token
  end
end

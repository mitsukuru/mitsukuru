require "test_helper"

class Api::V1::ProductPostsTest < ActionDispatch::IntegrationTest
  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  test "iOSアプリとして投稿でき、レスポンスにアプリIDが含まれる" do
    post '/api/v1/posts',
         params: { post: { title: 'App', description: 'd', body: 'b',
                           product_type: 'ios_app',
                           app_store_url: 'https://apps.apple.com/jp/app/x/id99' } },
         headers: auth_headers(users(:one))
    assert_response :created

    json = JSON.parse(response.body)['post']
    assert_equal 'ios_app', json['product_type']
    assert_equal '99', json['app_store_id']
  end

  test "WebサービスのURLがなければ投稿できない" do
    assert_no_difference 'Post.count' do
      post '/api/v1/posts',
           params: { post: { title: 'Web', description: 'd', body: 'b', product_type: 'web_service' } },
           headers: auth_headers(users(:one))
    end
    assert_response :unprocessable_entity
  end

  test "既存の投稿をWebサービスに変更できる" do
    patch "/api/v1/posts/#{posts(:one).id}",
          params: { post: { product_type: 'web_service', web_url: 'https://example.com' } },
          headers: auth_headers(users(:one))
    assert_response :success
    assert_equal 'https://example.com', posts(:one).reload.web_url
  end
end

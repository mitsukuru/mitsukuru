require "test_helper"

class Api::V1::OnboardingControllerTest < ActionDispatch::IntegrationTest
  REPOS = [
    { 'id' => 101, 'name' => 'kakeibo', 'full_name' => 'alice/kakeibo', 'description' => '家計簿アプリ',
      'html_url' => 'https://github.com/alice/kakeibo', 'language' => 'Swift', 'private' => false,
      'stargazers_count' => 3, 'forks_count' => 0, 'updated_at' => '2026-12-01T00:00:00Z', 'topics' => ['ios'] },
    { 'id' => 102, 'name' => 'secret', 'full_name' => 'alice/secret', 'html_url' => 'https://github.com/alice/secret',
      'private' => true }
  ].freeze

  setup do
    @user = users(:one)
    @requested = []
    @original_fetcher = GithubRepositories.fetcher
    GithubRepositories.fetcher = lambda do |uri, headers|
      @requested << [uri.to_s, headers]
      ['200', REPOS.to_json]
    end
  end

  teardown do
    GithubRepositories.fetcher = @original_fetcher
  end

  def auth_headers
    { 'Authorization' => "Bearer #{@user.api_token}" }
  end

  test "自分の公開リポジトリだけを返す（ダミーデータではない）" do
    get '/api/v1/onboarding/repositories', headers: auth_headers
    assert_response :success

    repos = JSON.parse(response.body)['repositories']
    assert_equal ['kakeibo'], repos.map { |r| r['name'] }
    assert_includes @requested.first.first, "/users/#{@user.name}/repos"
  end

  test "GitHubが失敗したらエラーを返す" do
    GithubRepositories.fetcher = ->(_uri, _headers) { ['500', ''] }
    get '/api/v1/onboarding/repositories', headers: auth_headers
    assert_response :bad_gateway
  end

  test "選んだリポジトリはGitHubから取り直した情報で投稿にする" do
    assert_difference '@user.posts.count', 1 do
      post '/api/v1/onboarding/complete',
           params: { repository: { id: 101, name: 'fake', html_url: 'javascript:alert(1)' } },
           headers: auth_headers
    end
    assert_response :success

    created = @user.posts.order(:id).last
    assert_equal 'kakeibo', created.title
    assert_equal 'https://github.com/alice/kakeibo', created.repository_url
    assert @user.reload.onboarding_completed
  end

  test "自分の公開リポジトリにないIDは受け付けない" do
    assert_no_difference 'Post.count' do
      post '/api/v1/onboarding/complete',
           params: { repository: { id: 102, name: 'secret', html_url: 'https://github.com/alice/secret' } },
           headers: auth_headers
    end
    assert_response :unprocessable_entity

    assert_no_difference 'Post.count' do
      post '/api/v1/onboarding/complete', params: { repository: { name: 'no-id' } }, headers: auth_headers
    end
    assert_response :bad_request
  end
end

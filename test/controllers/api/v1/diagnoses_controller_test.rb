require "test_helper"

class Api::V1::DiagnosesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  test "URLを送ると診断を受け付け、ジョブを登録する" do
    assert_enqueued_jobs 1, only: DiagnosisJob do
      post '/api/v1/diagnoses', params: { url: 'https://apps.apple.com/jp/app/x/id55' }
    end
    assert_response :accepted

    json = JSON.parse(response.body)['diagnosis']
    assert_equal 'pending', json['status']
    assert_equal 'ios_app', json['target_kind']
    assert json['token'].present?
    assert_nil json['id'] # 連番IDは返さない
  end

  test "正しくないURLは422を返す" do
    post '/api/v1/diagnoses', params: { url: 'javascript:alert(1)' }
    assert_response :unprocessable_entity
  end

  test "24時間以内の結果があれば、新しく診断せずにその結果を返す" do
    done = Diagnosis.create!(target_kind: 'web_service', target_key: 'https://example.com', target_url: 'https://example.com',
                             status: 'succeeded', completed_at: 1.hour.ago, result: { 'summary' => 'ok' })

    assert_no_enqueued_jobs do
      post '/api/v1/diagnoses', params: { url: 'https://EXAMPLE.com/' }
    end
    assert_response :ok
    assert_equal done.token, JSON.parse(response.body)['diagnosis']['token']
  end

  test "未ログインの診断は1時間に3回まで" do
    3.times do |i|
      post '/api/v1/diagnoses', params: { url: "https://example#{i}.com" }
      assert_response :accepted
    end

    post '/api/v1/diagnoses', params: { url: 'https://example-another.com' }
    assert_response :too_many_requests
  end

  test "投稿の診断は本人だけができる" do
    posts(:one).update!(product_type: 'web_service', web_url: 'https://example.com/app')

    post '/api/v1/diagnoses', params: { post_id: posts(:one).id }
    assert_response :unauthorized

    post '/api/v1/diagnoses', params: { post_id: posts(:one).id }, headers: auth_headers(users(:two))
    assert_response :not_found

    post '/api/v1/diagnoses', params: { post_id: posts(:one).id }, headers: auth_headers(users(:one))
    assert_response :accepted
    assert_equal posts(:one).id, Diagnosis.order(:id).last.post_id
  end

  test "URLを登録していない投稿は診断できない" do
    post '/api/v1/diagnoses', params: { post_id: posts(:one).id }, headers: auth_headers(users(:one))
    assert_response :unprocessable_entity
  end

  test "トークンで結果を見られる。存在しないトークンは404" do
    diagnosis = Diagnosis.create!(target_kind: 'web_service', target_key: 'https://example.com', target_url: 'https://example.com',
                                  status: 'succeeded', completed_at: Time.current, result: { 'summary' => 'ok' })

    get "/api/v1/diagnoses/#{diagnosis.token}"
    assert_response :success
    assert_equal 'ok', JSON.parse(response.body)['diagnosis']['result']['summary']

    get "/api/v1/diagnoses/#{diagnosis.id}"
    assert_response :not_found
  end

  test "投稿の最新の診断は本人だけが見られる" do
    Diagnosis.create!(post: posts(:one), target_kind: 'web_service', target_key: 'https://example.com',
                      target_url: 'https://example.com')

    get "/api/v1/posts/#{posts(:one).id}/diagnoses/latest", headers: auth_headers(users(:two))
    assert_response :not_found

    get "/api/v1/posts/#{posts(:one).id}/diagnoses/latest", headers: auth_headers(users(:one))
    assert_response :success
    assert_equal 'pending', JSON.parse(response.body)['diagnosis']['status']
  end
end

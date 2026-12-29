require "test_helper"

class Api::V1::DiagnosisSharingTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  def finished(user: nil, visibility: 'private', key: '55', name: '家計簿アプリ')
    Diagnosis.create!(
      user: user, visibility: visibility, target_kind: 'ios_app', target_key: key,
      target_url: "https://apps.apple.com/jp/app/id#{key}", status: 'succeeded', completed_at: 1.hour.ago,
      result: { 'subject' => { 'name' => name }, 'summary' => '優先して直したい点が1つあります。',
                'scores' => [{ 'label' => '売り方', 'score' => 80 }, { 'label' => '技術', 'score' => 100 }] }
    )
  end

  def json
    JSON.parse(response.body)['diagnosis']
  end

  test "非公開の診断は本人だけが見られる" do
    mine = finished(user: users(:one))

    get "/api/v1/diagnoses/#{mine.token}", headers: auth_headers(users(:one))
    assert_response :success
    assert_equal 'private', json['visibility']
    assert json['editable']
    assert_nil json['share_url']

    get "/api/v1/diagnoses/#{mine.token}", headers: auth_headers(users(:two))
    assert_response :not_found
    get "/api/v1/diagnoses/#{mine.token}"
    assert_response :not_found
  end

  test "未ログインで作った診断は、URLを知っている人が見られる（今までどおり）" do
    anonymous = finished
    get "/api/v1/diagnoses/#{anonymous.token}"
    assert_response :success
    assert_not json['editable']
  end

  test "公開した診断は誰でも見られ、共有用のURLがつく" do
    shared = finished(user: users(:one), visibility: 'public')
    get "/api/v1/diagnoses/#{shared.token}"
    assert_response :success
    assert_not json['editable']
    assert_equal "http://www.example.com/share/diagnoses/#{shared.token}", json['share_url']
  end

  test "公開するかは本人が選ぶ" do
    mine = finished(user: users(:one))

    patch "/api/v1/diagnoses/#{mine.token}", params: { visibility: 'public' }
    assert_response :unauthorized

    patch "/api/v1/diagnoses/#{mine.token}", params: { visibility: 'public' }, headers: auth_headers(users(:two))
    assert_response :not_found

    patch "/api/v1/diagnoses/#{mine.token}", params: { visibility: 'companies' }, headers: auth_headers(users(:one))
    assert_response :unprocessable_entity

    patch "/api/v1/diagnoses/#{mine.token}", params: { visibility: 'public' }, headers: auth_headers(users(:one))
    assert_response :success
    assert_equal 'public', mine.reload.visibility
    assert json['share_url'].present?

    patch "/api/v1/diagnoses/#{mine.token}", params: { visibility: 'private' }, headers: auth_headers(users(:one))
    assert_equal 'private', mine.reload.visibility
  end

  test "未ログインで作った診断は、ログインした人が引き取って公開できる" do
    anonymous = finished
    patch "/api/v1/diagnoses/#{anonymous.token}", params: { visibility: 'public' }, headers: auth_headers(users(:two))
    assert_response :success
    assert_equal users(:two), anonymous.reload.user
  end

  test "終わっていない診断は公開できない" do
    running = Diagnosis.create!(user: users(:one), target_kind: 'ios_app', target_key: '77',
                                target_url: 'https://apps.apple.com/jp/app/id77', status: 'running')
    patch "/api/v1/diagnoses/#{running.token}", params: { visibility: 'public' }, headers: auth_headers(users(:one))
    assert_response :unprocessable_entity
  end

  test "他人の非公開の診断は使い回さず、依頼した人用に結果を複製する" do
    others = finished(user: users(:one))

    assert_no_enqueued_jobs do
      post '/api/v1/diagnoses', params: { url: 'https://apps.apple.com/jp/app/x/id55' }, headers: auth_headers(users(:two))
    end
    assert_response :ok
    assert_not_equal others.token, json['token']
    copy = Diagnosis.find_by(token: json['token'])
    assert_equal users(:two), copy.user
    assert_equal 'private', copy.visibility
    assert_equal others.result, copy.result

    # 本人が同じURLを依頼したときは、そのまま返す
    post '/api/v1/diagnoses', params: { url: 'https://apps.apple.com/jp/app/x/id55' }, headers: auth_headers(users(:one))
    assert_equal others.token, json['token']
  end

  test "共有ページはSNS用の情報を返し、結果ページへ移る" do
    shared = finished(user: users(:one), visibility: 'public', name: '<script>家計簿</script>')

    get "/share/diagnoses/#{shared.token}"
    assert_response :success
    assert_match '<meta property="og:title" content="&lt;script&gt;家計簿&lt;/script&gt;のAI診断結果｜Mitsukuru">', response.body
    assert_match 'content="売り方80点・技術100点。優先して直したい点が1つあります。"', response.body
    assert_match "content=\"0;url=http://localhost:5173/diagnosis/#{shared.token}\"", response.body
    assert_match 'http://www.example.com/ogp/diagnosis.png', response.body
    assert_no_match(/<script>/, response.body)
  end

  test "非公開の診断の共有ページは開けない" do
    get "/share/diagnoses/#{finished(user: users(:one)).token}"
    assert_response :not_found
    get "/share/diagnoses/#{finished.token}"
    assert_response :not_found
  end
end

require "test_helper"

class Api::V1::ConsultationsControllerTest < ActionDispatch::IntegrationTest
  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  test "ログインしていないと見られない" do
    get '/api/v1/consultations'
    assert_response :unauthorized
  end

  test "回答待ち → 回答あり → 解決済み の順に、回答待ちの件数と一緒に返す" do
    solved = Consultation.create!(user: users(:one), title: '解決済み', solved_at: Time.current, created_at: 1.minute.ago)
    answered = Consultation.create!(user: users(:one), title: '回答あり', created_at: 2.minutes.ago)
    answered.answers.create!(user: users(:two), body: 'こうしてみては')
    waiting = Consultation.create!(
      user: users(:two), title: '何枚に増やすべき？', created_at: 1.day.ago,
      context: { 'app_name' => 'ふたり家計簿', 'headline' => 'スクリーンショットが同じジャンル・同じ規模より少ない',
                 'icon_url' => 'http://insecure.example.com/icon.png',
                 'comparison' => { 'key' => 'screenshot_count', 'unit' => '枚', 'mine' => 4, 'median' => 6.0,
                                   'higher_is_better' => true, 'peer_count' => 12, 'scope' => 'same_genre_and_scale',
                                   'genre' => 'Finance', 'extra' => 'x' } }
    )

    get '/api/v1/consultations', headers: auth_headers(users(:one))
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal [waiting.id, answered.id, solved.id], body['consultations'].map { |c| c['id'] }
    assert_equal %w[waiting answered solved], body['consultations'].map { |c| c['status'] }
    assert_equal 1, body['waiting_count']

    card = body['consultations'].first
    assert_equal 'ふたり家計簿', card['context']['app_name']
    assert_nil card['context']['icon_url']
    assert_equal 4, card['context']['comparison']['mine']
    assert_not card['context']['comparison'].key?('extra')
    assert_equal 'user-two', card['user']['name']
  end
end

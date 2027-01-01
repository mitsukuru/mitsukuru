require "test_helper"

class Api::V1::DashboardsControllerTest < ActionDispatch::IntegrationTest
  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  def dashboard(user = users(:one))
    get '/api/v1/dashboard', headers: auth_headers(user)
    assert_response :success
    JSON.parse(response.body)
  end

  setup do
    @this_month = Date.current.beginning_of_month
    @ios_post = posts(:one)
    @ios_post.update!(product_type: 'ios_app', app_store_url: 'https://apps.apple.com/jp/app/id123', published_at: 2.days.ago)
    @web = users(:one).posts.create!(title: '旅メモ', body: 'x', product_type: 'web_service', web_url: 'https://example.com',
                                     published_at: 1.day.ago)
  end

  test "ログインしていないと見られない" do
    get '/api/v1/dashboard'
    assert_response :unauthorized
  end

  test "自分のプロダクトだけを、数字・6か月の売上・診断の次にやることと一緒に返す" do
    ProductMetric.create!(post: @ios_post, month: @this_month.prev_month, revenue: 10_000, users_count: 300)
    ProductMetric.create!(post: @ios_post, month: @this_month, revenue: 12_000, users_count: 330)
    ProductMetric.create!(post: posts(:two), month: @this_month, revenue: 999_999)
    Diagnosis.create!(post: @ios_post, user: users(:one), target_kind: 'ios_app', target_key: '123', target_url: @ios_post.app_store_url,
                      status: 'succeeded', completed_at: 3.days.ago,
                      signals: { 'app' => { 'rating_count' => 18, 'rating' => 4.3, 'genre' => 'Finance' } },
                      result: { 'findings' => [{ 'id' => 'ios_screenshots_below_peers', 'title' => 'スクリーンショットが少ない',
                                                 'suggestion' => '中央値の6枚を目安に画像を足す' }] })

    body = dashboard
    assert_equal [@web.id, @ios_post.id], body['products'].map { |p| p['id'] }
    app = body['products'].last
    assert_equal({ 'month' => @this_month.to_s, 'revenue' => 12_000, 'revenue_change' => 20, 'users_count' => 330, 'users_change' => 10 },
                 app['metrics'])
    assert_equal 6, app['revenue_history'].size
    assert_equal [10_000, 12_000], app['revenue_history'].last(2).map { |m| m['revenue'] }
    assert_nil app['revenue_history'].first['revenue']
    assert_equal({ 'count' => 18, 'average' => 4.3 }, app['reviews'])
    assert_equal '中央値の6枚を目安に画像を足す', app['diagnosis']['next_action']
    assert_equal false, app['diagnosis']['stale']
    assert_equal true, app['can_diagnose']

    web = body['products'].first
    assert_nil web['metrics']
    assert_nil web['diagnosis']
    assert_nil web['reviews']

    # 今月の数字が入っていないのは旅メモだけ
    assert_equal [{ 'id' => @web.id, 'title' => '旅メモ' }], body['missing_metrics']
    # 合計は自分のプロダクトだけ。増減は両方の月に数字があるものだけで比べる
    assert_equal @this_month.to_s, body['totals']['month']
    assert_equal 12_000, body['totals']['revenue']
    assert_equal 20, body['totals']['revenue_change']
    assert_equal 18, body['totals']['reviews_count']
    assert_equal 4.3, body['totals']['rating_average']
  end

  test "今月の数字がまだ1件もなければ、合計は前の月で出す。古い診断には再診断をすすめる" do
    ProductMetric.create!(post: @ios_post, month: @this_month.prev_month, revenue: 5_000)
    Diagnosis.create!(post: @ios_post, user: users(:one), target_kind: 'ios_app', target_key: '123', target_url: @ios_post.app_store_url,
                      status: 'succeeded', completed_at: 60.days.ago, result: { 'findings' => [] })

    body = dashboard
    assert_equal @this_month.prev_month.to_s, body['totals']['month']
    assert_equal 5_000, body['totals']['revenue']
    assert_nil body['totals']['revenue_change']
    assert_equal 2, body['missing_metrics'].size
    app = body['products'].find { |p| p['id'] == @ios_post.id }
    assert_equal true, app['diagnosis']['stale']
    assert_nil app['diagnosis']['next_action']
  end

  test "自分の相談を新しい順に、状態と件数つきで返す" do
    old = Consultation.create!(user: users(:one), title: '古い相談', created_at: 2.days.ago, context: { 'app_name' => 'ふたり家計簿' })
    old.answers.create!(user: users(:two), body: 'こうしてみては')
    Consultation.create!(user: users(:one), title: '新しい相談', created_at: 1.hour.ago)
    Consultation.create!(user: users(:two), title: '他人の相談')

    body = dashboard
    assert_equal %w[新しい相談 古い相談], body['consultations'].map { |c| c['title'] }
    assert_equal %w[waiting answered], body['consultations'].map { |c| c['status'] }
    assert_equal 'ふたり家計簿', body['consultations'].last['app_name']
    assert_equal({ 'answered_count' => 1, 'waiting_count' => 1 }, body['consultation_summary'])
  end
end

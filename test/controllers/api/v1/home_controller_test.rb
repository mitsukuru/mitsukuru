require "test_helper"

class Api::V1::HomeControllerTest < ActionDispatch::IntegrationTest
  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  def products(headers = {})
    get '/api/v1/home/products', headers: headers
    assert_response :success
    JSON.parse(response.body)['products'].index_by { |p| p['id'] }
  end

  setup do
    @this_month = Date.current.beginning_of_month
    @product = posts(:one)
    @product.update!(product_type: 'ios_app', app_store_url: 'https://apps.apple.com/jp/app/id123', published_at: 30.days.ago)
    posts(:two).update!(published_at: 1.day.ago)
  end

  test "売上・ユーザー数と前の月からの増減、App Storeのレビュー数とアイコンを返す" do
    ProductMetric.create!(post: @product, month: @this_month.prev_month, revenue: 40_000, users_count: 2_000)
    ProductMetric.create!(post: @product, month: @this_month, revenue: 48_000, users_count: 2_100)
    Diagnosis.create!(post: @product, user: users(:one), target_kind: 'ios_app', target_key: '123', target_url: @product.app_store_url,
                      status: 'succeeded', completed_at: 2.days.ago,
                      signals: { 'app' => { 'rating_count' => 10, 'rating' => 4.0, 'genre' => 'Finance' } })
    Diagnosis.create!(post: @product, user: users(:one), target_kind: 'ios_app', target_key: '123', target_url: @product.app_store_url,
                      status: 'succeeded', completed_at: 1.hour.ago,
                      signals: { 'app' => { 'rating_count' => 86, 'rating' => 4.6123, 'genre' => 'Finance',
                                            'icon_url' => 'https://is1-ssl.mzstatic.com/image/icon.png',
                                            'screenshot_urls' => ['https://evil.example.com/shot.png'] } })

    card = products[@product.id]
    assert_equal 48_000, card['metrics']['revenue']
    assert_equal 20, card['metrics']['revenue_change']
    assert_equal 2_100, card['metrics']['users_count']
    assert_equal 5, card['metrics']['users_change']
    assert_equal false, card['metrics']['verified']
    assert_equal({ 'count' => 86, 'average' => 4.6 }, card['reviews'])
    assert_equal 'Finance', card['genre']
    assert_equal 'https://is1-ssl.mzstatic.com/image/icon.png', card['icon_url']
    # App Store以外の画像URLは出さない
    assert_nil card['image_url']
    assert_equal({ 'kind' => 'revenue_up', 'label' => '売上 +20%' }, card['highlight'])
  end

  test "売上を非公開にすると、本人以外には数字も増減も出さない" do
    @product.update!(revenue_public: false)
    ProductMetric.create!(post: @product, month: @this_month.prev_month, revenue: 1_000)
    ProductMetric.create!(post: @product, month: @this_month, revenue: 9_000, users_count: 30)

    other = products(auth_headers(users(:two)))[@product.id]
    assert_nil other['metrics']['revenue']
    assert_nil other['metrics']['revenue_change']
    assert_equal true, other['metrics']['revenue_hidden']
    assert_equal 30, other['metrics']['users_count']
    assert_nil other['highlight']

    mine = products(auth_headers(users(:one)))[@product.id]
    assert_equal 9_000, mine['metrics']['revenue']
    assert_equal true, mine['metrics']['revenue_hidden']
  end

  test "数字が未入力でも一覧に出る。新しい投稿は「新着」、Webサービスにはレビュー欄がない" do
    posts(:two).update!(product_type: 'web_service', web_url: 'https://example.com')
    card = products[posts(:two).id]
    assert_nil card['metrics']['revenue']
    assert_nil card['metrics']['users_count']
    assert_nil card['reviews']
    assert_equal 'new', card['highlight']['kind']
  end

  test "非公開の投稿は他人の一覧に出ない" do
    @product.update!(visibility: 'private')
    assert_not_includes products(auth_headers(users(:two))).keys, @product.id
    assert_includes products(auth_headers(users(:one))).keys, @product.id
  end
end

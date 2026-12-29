require "test_helper"

class Api::V1::PostMetricsTest < ActionDispatch::IntegrationTest
  def auth_headers(user)
    { 'Authorization' => "Bearer #{user.api_token}" }
  end

  setup do
    @this_month = Date.current.beginning_of_month
  end

  test "投稿と一緒に今月の売上・ユーザー数を保存できる（区切りのカンマは取り除く）" do
    assert_difference -> { ProductMetric.count }, 1 do
      post '/api/v1/posts', headers: auth_headers(users(:one)),
                            params: { post: { title: '新しいアプリ', body: 'x', revenue_public: 'false',
                                              metrics: { revenue: '48,000', users_count: '2100' } } }
    end
    assert_response :created
    created = Post.find(JSON.parse(response.body)['post']['id'])
    assert_equal false, created.revenue_public
    metric = created.product_metrics.first
    assert_equal [@this_month, 48_000, 2_100], [metric.month, metric.revenue, metric.users_count]
  end

  test "数字が正しくないときは投稿も保存しない" do
    assert_no_difference -> { Post.count } do
      post '/api/v1/posts', headers: auth_headers(users(:one)),
                            params: { post: { title: '新しいアプリ', body: 'x', metrics: { revenue: '-5', users_count: 'たくさん' } } }
    end
    assert_response :unprocessable_entity
    errors = JSON.parse(response.body)['errors'].join
    assert_includes errors, '月の売上'
    assert_includes errors, 'ユーザー数'
  end

  test "空欄だけなら記録を作らない" do
    assert_no_difference -> { ProductMetric.count } do
      post '/api/v1/posts', headers: auth_headers(users(:one)),
                            params: { post: { title: '新しいアプリ', body: 'x', metrics: { revenue: '', users_count: '' } } }
    end
    assert_response :created
  end

  test "編集では今月の記録を上書きし、詳細では本人にだけ今月の数字を返す" do
    target = posts(:one)
    ProductMetric.create!(post: target, month: @this_month, revenue: 1_000, users_count: 10)

    patch "/api/v1/posts/#{target.id}", headers: auth_headers(users(:one)),
                                        params: { post: { title: target.title, metrics: { revenue: '2000', users_count: '' } } }
    assert_response :success
    assert_equal({ 'revenue' => 2_000, 'users_count' => nil }, JSON.parse(response.body)['post']['current_metrics'])
    metric = target.product_metrics.find_by(month: @this_month)
    assert_equal [2_000, nil], [metric.revenue, metric.users_count]
    assert_equal 1, target.product_metrics.count

    get "/api/v1/posts/#{target.id}", headers: auth_headers(users(:one))
    assert_equal({ 'revenue' => 2_000, 'users_count' => nil }, JSON.parse(response.body)['post']['current_metrics'])

    get "/api/v1/posts/#{target.id}", headers: auth_headers(users(:two))
    assert_not JSON.parse(response.body)['post'].key?('current_metrics')
  end

  test "他人の投稿の数字は変えられない" do
    patch "/api/v1/posts/#{posts(:one).id}", headers: auth_headers(users(:two)),
                                             params: { post: { title: 'x', metrics: { revenue: '999' } } }
    assert_response :forbidden
    assert_equal 0, ProductMetric.count
  end
end

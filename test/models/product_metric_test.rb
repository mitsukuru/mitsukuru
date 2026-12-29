require "test_helper"

class ProductMetricTest < ActiveSupport::TestCase
  setup do
    @post = posts(:one)
    @this_month = Date.current.beginning_of_month
  end

  test "月は1日にそろえて保存し、同じ月は1件だけ" do
    metric = ProductMetric.create!(post: @post, month: @this_month + 14, revenue: 100)
    assert_equal @this_month, metric.month
    assert_not ProductMetric.new(post: @post, month: @this_month, revenue: 1).valid?
  end

  test "マイナスや小数は受け付けない" do
    assert_not ProductMetric.new(post: @post, month: @this_month, revenue: -1).valid?
    metric = ProductMetric.new(post: @post, month: @this_month, users_count: '12.5')
    assert_not metric.valid?
    assert_includes metric.errors.full_messages.join, 'ユーザー数'
  end

  test "いちばん新しい月の数字と、前の月からの増減を返す" do
    ProductMetric.create!(post: @post, month: @this_month.prev_month, revenue: 10_000, users_count: 200)
    ProductMetric.create!(post: @post, month: @this_month, revenue: 12_000, users_count: 150)

    summary = ProductMetric.summaries_for([@post.id])[@post.id]
    assert_equal @this_month, summary[:month]
    assert_equal 12_000, summary[:revenue]
    assert_equal 20, summary[:revenue_change]
    assert_equal(-25, summary[:users_change])
  end

  test "前の月がない・前の月が0のときは増減を出さない" do
    ProductMetric.create!(post: @post, month: @this_month << 2, revenue: 5_000)
    ProductMetric.create!(post: @post, month: @this_month, revenue: 8_000, users_count: 10)
    ProductMetric.create!(post: posts(:two), month: @this_month.prev_month, revenue: 0)
    ProductMetric.create!(post: posts(:two), month: @this_month, revenue: 3_000)

    summaries = ProductMetric.summaries_for([@post.id, posts(:two).id])
    assert_nil summaries[@post.id][:revenue_change]
    assert_nil summaries[@post.id][:users_change]
    assert_nil summaries[posts(:two).id][:revenue_change]
  end
end

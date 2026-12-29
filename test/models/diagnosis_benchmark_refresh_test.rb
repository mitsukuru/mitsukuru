require "test_helper"
require "rake"

class DiagnosisBenchmarkRefreshTest < ActiveSupport::TestCase
  def make(key, rating_count, genre: 'Finance', benchmark: { 'available' => false, 'message' => '比較データを集めています' })
    Diagnosis.create!(
      target_kind: 'ios_app', target_key: key.to_s, target_url: "https://apps.apple.com/jp/app/id#{key}",
      status: 'succeeded', genre: genre, completed_at: Time.current,
      result: {
        'subject' => { 'name' => "アプリ#{key}" },
        'scores' => [{ 'key' => 'marketing', 'label' => '売り方', 'score' => 70 }],
        'top_improvements' => [{ 'title' => 'スクリーンショットを増やす' }],
        'review_topics' => [{ 'label' => '広告', 'count' => 2 }],
        'metrics' => { 'rating_count' => rating_count, 'screenshot_count' => 3, 'days_since_update' => 30, 'description_length' => 200 },
        'benchmark' => benchmark
      }
    )
  end

  test "先に診断して比較が空のまま保存されたアプリも、表示時は今ある比較データで比べる" do
    first = make(1, 50)
    assert_equal false, first.result.dig('benchmark', 'available')

    (2..6).each { |i| make(i, 40 + i) }

    shown = first.reload.as_api_json[:result]['benchmark']
    assert shown['available']
    assert_equal 'same_genre_and_scale', shown['scope']
    assert_equal 5, shown['peer_count']
    # 保存してある結果は変えない
    assert_equal false, first.reload.result.dig('benchmark', 'available')
  end

  test "Webサービスの結果はそのまま返す" do
    web = Diagnosis.create!(target_kind: 'web_service', target_key: 'example.com', target_url: 'https://example.com',
                            status: 'succeeded', completed_at: Time.current, result: { 'benchmark' => { 'available' => false } })
    assert_equal({ 'available' => false }, web.as_api_json[:result]['benchmark'])
  end

  test "確認用レポートで、ジャンル・規模ごとの件数と各規模のサンプルが出る" do
    (1..6).each { |i| make(i, 40 + i) }
    make(7, 5000, genre: 'Travel')

    Rails.application.load_tasks unless Rake::Task.task_defined?('diagnostics:report')
    task = Rake::Task['diagnostics:report']
    task.reenable
    out, = capture_io { task.invoke }

    assert_match 'Finance: 小 6件 / 中 0件 / 大 0件', out
    assert_match 'Travel: 小 0件 / 中 0件 / 大 1件', out
    assert_match(/\[Finance・小\] アプリ\d/, out)
    assert_match '同じジャンル・同じ規模の5件と比較', out
    assert_match '比較: なし（同じジャンル（Travel）の比較データを集めています（現在0件））', out
    assert_match '改善1: スクリーンショットを増やす', out
    assert_match '低評価の不満: 広告 2', out
  end
end

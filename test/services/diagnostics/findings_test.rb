require "test_helper"

class Diagnostics::FindingsTest < ActiveSupport::TestCase
  def ios_signals
    Diagnostics::IosCollector.new('1234567890', http: DiagnosticsTestHelper::FakeHttp.new).call
  end

  test "iOSアプリの所見には必ず根拠と提案がつき、重要度の高い順に並ぶ" do
    findings = Diagnostics::Findings.new(ios_signals, now: Time.zone.parse('2026-12-14')).call
    ids = findings.map { |f| f['id'] }

    %w[ios_few_screenshots ios_short_description ios_stale ios_low_rating ios_many_low_reviews].each do |id|
      assert_includes ids, id
    end
    assert findings.all? { |f| f['evidence'].present? && f['suggestion'].present? }
    assert_equal 'high', findings.first['severity']
  end

  test "低評価レビューの不満を分類して数える" do
    topics = Diagnostics::Findings.review_topics(ios_signals.dig('reviews', 'low_rating_samples'))
    crash = topics.find { |t| t['key'] == 'crash' }
    assert_equal 2, crash['count']
    assert_equal 'crash', topics.first['key']
  end

  test "実際のレビューに多い言い回しも分類する" do
    # 実在のレビューではなく、よくある言い回しをまねて書いた例
    reviews = [
      { 'title' => '入力しづらい', 'content' => '数字のボタンが小さくなって使いづらくなりました。前のに戻してほしいです。' },
      { 'title' => '日付', 'content' => '別のアプリから戻ると日付が勝手に今日に変わります。' },
      { 'title' => '残高', 'content' => '何もしていないのに残高が合わなくなりました。' },
      { 'title' => '設定', 'content' => '英語表示のままで、日本語にする方法が分かりません。' },
      { 'title' => '項目数', 'content' => '10項目では足りないので増やしてほしい。' }
    ]
    counts = Diagnostics::Findings.review_topics(reviews).to_h { |t| [t['key'], t['count']] }

    assert_equal 2, counts['usability']
    assert_equal 2, counts['bug']
    assert_equal 1, counts['update']
    assert_equal 2, counts['request']
    covered = reviews.count { |r| Diagnostics::Findings::REVIEW_TOPICS.values.any? { |t| "#{r['title']} #{r['content']}".match?(t[:pattern]) } }
    assert_equal reviews.size, covered
  end

  test "英単語は別の単語の一部に反応しない" do
    english = [{ 'title' => 'Bad', 'content' => 'This app is bad and the flag icon is broken' }]
    keys = Diagnostics::Findings.review_topics(english).map { |t| t['key'] }
    assert_not_includes keys, 'ads'
    assert_not_includes keys, 'slow'

    ads = [{ 'title' => 'Too many ads', 'content' => 'An ad plays with sound' },
           { 'title' => '宣伝が多い', 'content' => '編集するたびにCMが出る' }]
    assert_equal [['ads', 2]], Diagnostics::Findings.review_topics(ads).map { |t| [t['key'], t['count']] }
  end

  test "比較で中央値よりはっきり劣る項目だけを所見にする" do
    benchmark = {
      'available' => true, 'scope' => 'same_genre', 'peer_count' => 20,
      'items' => [
        { 'key' => 'screenshot_count', 'mine' => 4, 'median' => 6.0 },
        { 'key' => 'description_length', 'mine' => 92, 'median' => 780.0 },
        { 'key' => 'days_since_update', 'mine' => 40, 'median' => 30.0 },
        { 'key' => 'rating_count', 'mine' => 30, 'median' => 40.0 }
      ]
    }
    found = Diagnostics::Findings.from_benchmark(benchmark, [])
    assert_equal %w[ios_screenshots_below_peers ios_description_below_peers], found.map { |f| f['id'] }
    assert_match '同じジャンル', found.first['title']
    assert_match '中央値: 6枚', found.first['evidence']
    assert_match '中央値の6枚', found.first['suggestion']

    # 同じ観点の所見がすでにあるときは重ねない
    assert_equal ['ios_description_below_peers'],
                 Diagnostics::Findings.from_benchmark(benchmark, ['ios_few_screenshots']).map { |f| f['id'] }

    # 比較が出せないときは何も足さない
    assert_empty Diagnostics::Findings.from_benchmark({ 'available' => false }, [])
  end

  test "Webサービスの所見を出す" do
    signals = Diagnostics::WebCollector.new('http://example.com', http: DiagnosticsTestHelper::FakeHttp.new(elapsed_ms: 3500)).call
    ids = Diagnostics::Findings.new(signals).call.map { |f| f['id'] }

    %w[web_no_https web_no_viewport web_no_description web_no_h1 web_no_cta web_missing_alt web_slow].each do |id|
      assert_includes ids, id
    end
  end

  test "点数は0〜100で、AIなしの改善トップ3も所見を根拠にする" do
    findings = Diagnostics::Findings.new(ios_signals, now: Time.zone.parse('2026-12-14')).call
    scores = Diagnostics::Scoring.category_scores(findings)
    assert scores.all? { |s| (0..100).cover?(s['score']) }

    top = Diagnostics::Scoring.rule_top_improvements(findings)
    assert_equal 3, top.size
    assert top.all? { |i| (i['finding_ids'] - findings.map { |f| f['id'] }).empty? }
  end
end

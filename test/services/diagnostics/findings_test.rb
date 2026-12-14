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

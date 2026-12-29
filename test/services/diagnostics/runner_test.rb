require "test_helper"

class Diagnostics::RunnerTest < ActiveSupport::TestCase
  def new_diagnosis(kind: 'ios_app', key: '1234567890', url: 'https://apps.apple.com/jp/app/id1234567890')
    Diagnosis.create!(target_kind: kind, target_key: key, target_url: url)
  end

  test "公開データを集めて結果を保存する（AIあり）" do
    advisor = DiagnosticsTestHelper::FakeAdvisor.new
    diagnosis = Diagnostics::Runner.new(new_diagnosis, http: DiagnosticsTestHelper::FakeHttp.new, advisor: advisor).call

    assert_equal 'succeeded', diagnosis.status
    assert diagnosis.ai_used
    assert_equal 'Finance', diagnosis.genre
    assert_equal 'AIの提案', diagnosis.result['top_improvements'].first['title']
    assert_equal 3, diagnosis.result['scores'].size
    assert diagnosis.result['findings'].any?
    assert_equal false, diagnosis.result['benchmark']['available'] # 比較相手がまだいない
  end

  test "AIを使わなくてもルールだけで結果を出す" do
    diagnosis = Diagnostics::Runner.new(new_diagnosis, http: DiagnosticsTestHelper::FakeHttp.new, use_ai: false).call

    assert_equal 'succeeded', diagnosis.status
    assert_not diagnosis.ai_used
    assert_equal 3, diagnosis.result['top_improvements'].size
  end

  test "所見が前回と同じなら、AIを呼ばずに前回の提案を使い回す" do
    advisor = DiagnosticsTestHelper::FakeAdvisor.new
    Diagnostics::Runner.new(new_diagnosis, http: DiagnosticsTestHelper::FakeHttp.new, advisor: advisor).call
    second = Diagnostics::Runner.new(new_diagnosis, http: DiagnosticsTestHelper::FakeHttp.new, advisor: advisor).call

    assert_equal 1, advisor.calls
    assert second.ai_used
    assert_equal 'AIの提案', second.result['top_improvements'].first['title']
  end

  test "同じジャンルの診断が5件以上あれば比較を出す" do
    6.times do |i|
      Diagnosis.create!(target_kind: 'ios_app', target_key: "peer#{i}", target_url: 'https://apps.apple.com/app/id1',
                        status: 'succeeded', genre: 'Finance', completed_at: 1.day.ago,
                        result: { 'metrics' => { 'screenshot_count' => 5, 'rating_count' => 30 + i,
                                                 'days_since_update' => 30, 'description_length' => 800 } })
    end

    diagnosis = Diagnostics::Runner.new(new_diagnosis, http: DiagnosticsTestHelper::FakeHttp.new, use_ai: false).call
    benchmark = diagnosis.result['benchmark']

    assert benchmark['available']
    assert_equal 'same_genre_and_scale', benchmark['scope']
    shots = benchmark['items'].find { |i| i['key'] == 'screenshot_count' }
    assert_equal 2, shots['mine']
    assert_equal 5.0, shots['median']
  end

  test "同じジャンル・同じ規模より劣っている点を、改善の候補に入れる" do
    6.times do |i|
      Diagnosis.create!(target_kind: 'ios_app', target_key: "peer#{i}", target_url: 'https://apps.apple.com/app/id1',
                        status: 'succeeded', genre: 'Finance', completed_at: 1.day.ago,
                        result: { 'metrics' => { 'screenshot_count' => 5, 'rating_count' => 90 + i,
                                                 'days_since_update' => 30, 'description_length' => 800 } })
    end

    diagnosis = Diagnostics::Runner.new(new_diagnosis, http: DiagnosticsTestHelper::FakeHttp.new, use_ai: false).call
    ids = diagnosis.result['findings'].map { |f| f['id'] }

    # 評価の数 42件 は中央値（92.5件）の半分以下
    assert_includes ids, 'ios_ratings_below_peers'
    rating = diagnosis.result['findings'].find { |f| f['id'] == 'ios_ratings_below_peers' }
    assert_match '同じジャンル・同じ規模', rating['title']
    assert_match '42件', rating['evidence']
    # スクリーンショット（2枚）は「3枚未満」の所見がすでにあるので重ねない
    assert_includes ids, 'ios_few_screenshots'
    assert_not_includes ids, 'ios_screenshots_below_peers'
    # 重要度の順に並ぶ
    order = Diagnostics::Findings::SEVERITY_ORDER
    assert_equal ids, diagnosis.result['findings'].sort_by { |f| [order[f['severity']], f['id']] }.map { |f| f['id'] }
  end

  test "レビューが取れなかったときは、理由を結果に残して診断は続ける" do
    http = DiagnosticsTestHelper::FakeHttp.new(review_error: 'HTTP 403')
    diagnosis = Diagnostics::Runner.new(new_diagnosis, http: http, use_ai: false).call

    assert_equal 'succeeded', diagnosis.status
    assert_equal 0, diagnosis.signals.dig('reviews', 'fetched_count')
    assert_includes diagnosis.signals.dig('reviews', 'fetch_errors').first, 'HTTP 403'
    assert diagnosis.result['data_notes'].any? { |n| n.include?('レビューの一部を取得できませんでした') }
  end

  test "取得に失敗したら、利用者に見せられる理由つきで失敗にする" do
    failing = Class.new(DiagnosticsTestHelper::FakeHttp) do
      def get_web_page(_url)
        raise Diagnostics::Http::FetchError, '公開されていないアドレスのため取得できません'
      end
    end.new

    diagnosis = new_diagnosis(kind: 'web_service', key: 'http://10.0.0.1', url: 'http://10.0.0.1')
    Diagnostics::Runner.new(diagnosis, http: failing, use_ai: false).call

    assert_equal 'failed', diagnosis.status
    assert_equal '公開されていないアドレスのため取得できません', diagnosis.error_message
  end
end

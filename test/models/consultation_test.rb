require "test_helper"
require "minitest/mock"

class ConsultationTest < ActiveSupport::TestCase
  def consult(title, created_at:, answers: 0, solved: false)
    c = Consultation.create!(user: users(:one), title: title, created_at: created_at)
    answers.times { |i| c.answers.create!(user: users(:two), body: "回答#{i}") }
    c.update!(solved_at: Time.current) if solved
    c.reload
  end

  test "状態は 回答待ち → 回答あり → 解決済み" do
    c = consult('A', created_at: 1.hour.ago)
    assert_equal 'waiting', c.status
    c.answers.create!(user: users(:two), body: 'こうしてみては')
    assert_equal 'answered', c.reload.status
    assert_equal 1, c.answers_count
    c.update!(solved_at: Time.current)
    assert_equal 'solved', c.status
  end

  test "一覧は回答待ちを先に、解決済みを最後に、同じ状態の中は新しい順" do
    solved = consult('解決済み', created_at: 1.minute.ago, answers: 2, solved: true)
    answered_old = consult('回答あり・古い', created_at: 3.days.ago, answers: 1)
    waiting_old = consult('回答待ち・古い', created_at: 2.days.ago)
    answered_new = consult('回答あり・新しい', created_at: 1.hour.ago, answers: 3)
    waiting_new = consult('回答待ち・新しい', created_at: 10.minutes.ago)

    assert_equal [waiting_new, waiting_old, answered_new, answered_old, solved].map(&:id), Consultation.for_feed.map(&:id)
    assert_equal 2, Consultation.waiting.count
  end

  test "所見から、アプリ名・結論・比較の数字を取り出す" do
    diagnosis = Diagnosis.create!(
      target_kind: 'ios_app', target_key: '111', target_url: 'https://apps.apple.com/jp/app/id111',
      status: 'succeeded', genre: 'Travel',
      signals: { 'app' => { 'icon_url' => 'https://is1-ssl.mzstatic.com/icon.png' } },
      result: {
        'subject' => { 'name' => '旅メモ' },
        'metrics' => { 'description_length' => 120 },
        'findings' => [{ 'id' => 'ios_description_below_peers', 'title' => '説明文が同じジャンル・同じ規模より短い' }]
      }
    )
    benchmark = { 'available' => true, 'genre' => 'Travel', 'scope' => 'same_genre_and_scale', 'peer_count' => 12,
                  'items' => [{ 'key' => 'description_length', 'unit' => '文字', 'mine' => 120, 'median' => 480.0,
                                'higher_is_better' => true, 'peer_count' => 12 }] }
    fake = Struct.new(:result) { def call = result }.new(benchmark)

    context = Diagnostics::Benchmark.stub(:new, ->(*_args, **_kw) { fake }) do
      Consultation.context_from(diagnosis, 'ios_description_below_peers')
    end

    assert_equal '旅メモ', context['app_name']
    assert_equal '説明文が同じジャンル・同じ規模より短い', context['headline']
    assert_equal 'https://is1-ssl.mzstatic.com/icon.png', context['icon_url']
    assert_equal({ 'key' => 'description_length', 'unit' => '文字', 'mine' => 120, 'median' => 480.0,
                   'higher_is_better' => true, 'peer_count' => 12, 'scope' => 'same_genre_and_scale', 'genre' => 'Travel' },
                 context['comparison'])
    assert_nil Consultation.context_from(diagnosis, 'no_such_finding')
  end
end

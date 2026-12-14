require "test_helper"

class Diagnostics::AiAdvisorTest < ActiveSupport::TestCase
  class FakeClient
    attr_reader :parameters

    def initialize(content)
      @content = content
    end

    def chat(parameters:)
      @parameters = parameters
      { 'choices' => [{ 'message' => { 'content' => @content } }] }
    end
  end

  def findings
    [
      { 'id' => 'ios_stale', 'category' => 'technical', 'severity' => 'high', 'title' => 't', 'evidence' => 'e' },
      { 'id' => 'ios_few_screenshots', 'category' => 'marketing', 'severity' => 'medium', 'title' => 't', 'evidence' => 'e' }
    ]
  end

  def advise_with(content)
    Diagnostics::AiAdvisor.new(client: FakeClient.new(content))
                          .advise(signals: { 'kind' => 'ios_app' }, findings: findings, review_topics: [], benchmark: {})
  end

  test "所見を根拠にした提案だけを残す" do
    result = advise_with({
      'summary' => 'まとめ',
      'top_improvements' => [
        { 'title' => '更新する', 'reason' => 'r', 'how' => 'h', 'finding_ids' => %w[ios_stale made_up] },
        { 'title' => '根拠なし', 'reason' => 'r', 'how' => 'h', 'finding_ids' => ['made_up'] }
      ],
      'category_comments' => { 'technical' => 'c', 'unknown' => 'x' }
    }.to_json)

    assert_equal 1, result['top_improvements'].size
    assert_equal ['ios_stale'], result['top_improvements'][0]['finding_ids']
    assert_equal 'technical', result['top_improvements'][0]['category']
    assert_equal ['technical'], result['category_comments'].keys
  end

  test "根拠のある提案がなければ nil を返し、ルールの結果に戻す" do
    assert_nil advise_with({ 'top_improvements' => [{ 'title' => 'a', 'reason' => 'b', 'how' => 'c', 'finding_ids' => ['x'] }] }.to_json)
    assert_nil advise_with('not json')
  end

  test "所見がなければAIを呼ばない" do
    client = FakeClient.new('{}')
    result = Diagnostics::AiAdvisor.new(client: client).advise(signals: {}, findings: [], review_topics: [], benchmark: {})
    assert_nil result
    assert_nil client.parameters
  end
end

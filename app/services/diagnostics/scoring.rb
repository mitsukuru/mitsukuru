module Diagnostics
  # 所見から観点ごとの点数と、AIを使わないときの改善トップ3を作る
  class Scoring
    PENALTY = { 'high' => 30, 'medium' => 15, 'low' => 5 }.freeze

    def self.category_scores(findings)
      Findings::CATEGORIES.map do |key, label|
        items = findings.select { |f| f['category'] == key }
        score = [100 - items.sum { |f| PENALTY.fetch(f['severity'], 0) }, 0].max
        { 'key' => key, 'label' => label, 'score' => score, 'finding_count' => items.size }
      end
    end

    # 重要度の高い所見から3つ。所見そのものを根拠として付ける。
    def self.rule_top_improvements(findings)
      findings.first(3).map do |f|
        {
          'title' => f['title'],
          'reason' => f['detail'],
          'how' => f['suggestion'],
          'category' => f['category'],
          'finding_ids' => [f['id']]
        }
      end
    end

    def self.rule_summary(findings)
      return '公開データから見る限り、大きな問題は見つかりませんでした。' if findings.empty?

      high = findings.count { |f| f['severity'] == 'high' }
      head = findings.first(2).map { |f| "「#{f['title']}」" }.join('と')
      if high.positive?
        "優先して直したい点が#{high}つあります。まずは#{head}から取り組むと効果が出やすいです。"
      else
        "致命的な問題は見つかりませんでした。#{head}を直すと、さらに伝わりやすくなります。"
      end
    end
  end
end

# AI診断の結果について、ほかの開発者に意見を聞く相談。
# 状態は3つ：回答待ち（回答0件）→ 回答あり → 解決済み（投稿者が「解決した」を押した）
class Consultation < ApplicationRecord
  # 所見のIDと、比較データの項目の対応
  FINDING_METRICS = {
    'ios_screenshots_below_peers' => 'screenshot_count',
    'ios_few_screenshots' => 'screenshot_count',
    'ios_description_below_peers' => 'description_length',
    'ios_short_description' => 'description_length',
    'ios_update_slower_than_peers' => 'days_since_update',
    'ios_stale' => 'days_since_update',
    'ios_ratings_below_peers' => 'rating_count',
    'ios_few_ratings' => 'rating_count'
  }.freeze

  belongs_to :user
  belongs_to :post, optional: true
  belongs_to :diagnosis, optional: true
  has_many :answers, class_name: 'ConsultationAnswer', dependent: :destroy

  serialize :context, JSON

  validates :title, presence: true, length: { maximum: 120 }
  validates :body, length: { maximum: 5000 }

  # 回答待ち → 回答あり → 解決済み の順。同じ状態の中では新しい順。
  scope :for_feed, lambda {
    order(Arel.sql('CASE WHEN consultations.solved_at IS NOT NULL THEN 2 WHEN consultations.answers_count = 0 THEN 0 ELSE 1 END'),
          created_at: :desc)
  }
  scope :waiting, -> { where(solved_at: nil, answers_count: 0) }

  def status
    return 'solved' if solved_at.present?

    answers_count.zero? ? 'waiting' : 'answered'
  end

  # 診断結果のある所見から、カードに出す内容（アプリ名・結論・比較の数字）を作る。
  # 相談を作った時点の内容を残すので、あとで再診断しても相談の前提は変わらない。
  def self.context_from(diagnosis, finding_id)
    result = diagnosis.result_with_current_benchmark || {}
    finding = Array(result['findings']).find { |f| f['id'] == finding_id }
    return nil unless finding

    context = {
      'app_name' => result.dig('subject', 'name'),
      'icon_url' => diagnosis.signals.is_a?(Hash) ? diagnosis.signals.dig('app', 'icon_url') : nil,
      'headline' => finding['title']
    }
    benchmark = result['benchmark']
    item = Array(benchmark&.dig('items')).find { |i| i['key'] == FINDING_METRICS[finding_id] }
    if item && benchmark['available']
      context['comparison'] = {
        'key' => item['key'], 'unit' => item['unit'], 'mine' => item['mine'], 'median' => item['median'],
        'higher_is_better' => item['higher_is_better'], 'peer_count' => benchmark['peer_count'],
        'scope' => benchmark['scope'], 'genre' => benchmark['genre']
      }
    end
    context
  end
end

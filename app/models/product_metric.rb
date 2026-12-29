# プロダクトの月ごとの数字（売上・ユーザー数）。今は開発者本人が入力した数字だけを持つ。
class ProductMetric < ApplicationRecord
  MAX_VALUE = 100_000_000_000 # 入力ミスで桁が大きくなりすぎたものを弾く

  belongs_to :post

  before_validation { self.month = month&.beginning_of_month }

  validates :month, presence: true, uniqueness: { scope: :post_id }
  validates :revenue, :users_count,
            numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: MAX_VALUE,
                            message: 'は0以上の整数で入力してください' },
            allow_nil: true

  HUMAN_ATTRIBUTE_NAMES = { 'revenue' => '月の売上', 'users_count' => 'ユーザー数' }.freeze

  def self.human_attribute_name(attr, options = {})
    HUMAN_ATTRIBUTE_NAMES[attr.to_s] || super
  end

  # 投稿ごとに、いちばん新しい月の数字と、その前の月からの増減（%）をまとめる。
  # 前の月の数字がないとき、前の月が0のときは増減を出さない。
  def self.summaries_for(post_ids)
    rows = where(post_id: post_ids).where('month >= ?', 13.months.ago.to_date.beginning_of_month).order(month: :desc)
    rows.group_by(&:post_id).transform_values do |list|
      latest = list.first
      previous = list.find { |m| m.month == latest.month.prev_month }
      {
        month: latest.month,
        revenue: latest.revenue,
        users_count: latest.users_count,
        revenue_change: change_percent(previous&.revenue, latest.revenue),
        users_change: change_percent(previous&.users_count, latest.users_count)
      }
    end
  end

  def self.change_percent(before, after)
    return nil if before.nil? || after.nil? || before.zero?

    ((after - before) * 100.0 / before).round
  end
end

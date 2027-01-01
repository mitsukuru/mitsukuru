# ダッシュボード：ログインしている本人の、プロダクトの数字・AI診断の次にやること・自分の相談
class Api::V1::DashboardsController < ApplicationController
  include CardUrls

  HISTORY_MONTHS = 6     # 売上の推移を出す月数
  STALE_DAYS = 30        # この日数より前の診断なら、再診断をすすめる
  CONSULTATIONS_LIMIT = 5

  before_action :require_login

  # GET /api/v1/dashboard
  def show
    posts = current_user.posts.order(published_at: :desc, id: :desc).to_a
    ids = posts.map(&:id)
    this_month = Date.current.beginning_of_month
    metrics = ProductMetric.where(post_id: ids).where('month >= ?', (this_month << (HISTORY_MONTHS - 1))).to_a
    by_post = metrics.group_by(&:post_id)
    summaries = ProductMetric.summaries_for(ids)
    diagnoses = latest_diagnoses(ids)
    months = (0...HISTORY_MONTHS).map { |i| this_month << (HISTORY_MONTHS - 1 - i) }

    render json: {
      status: 200,
      month: this_month,
      missing_metrics: posts.reject { |p| entered?(by_post[p.id], this_month) }.map { |p| { id: p.id, title: p.title } },
      totals: totals(metrics, diagnoses.values, this_month),
      products: posts.map { |p| product_json(p, summaries[p.id], by_post[p.id] || [], diagnoses[p.id], months) },
      consultation_summary: {
        answered_count: current_user.consultations.where(solved_at: nil).where('answers_count > 0').count,
        waiting_count: current_user.consultations.waiting.count
      },
      consultations: current_user.consultations.order(created_at: :desc).limit(CONSULTATIONS_LIMIT).map { |c| consultation_json(c) }
    }
  end

  private

  def entered?(rows, month)
    Array(rows).any? { |m| m.month == month && (m.revenue || m.users_count) }
  end

  # 投稿ごとの、いちばん新しい成功した診断
  def latest_diagnoses(post_ids)
    latest_ids = Diagnosis.succeeded.where(post_id: post_ids).group(:post_id).maximum(:id).values
    Diagnosis.where(id: latest_ids).index_by(&:post_id)
  end

  # 合計は今月の数字で出す。今月分がまだ1件もなければ、前の月の数字で出す。
  def totals(metrics, diagnoses, this_month)
    month = metrics.any? { |m| m.month == this_month && (m.revenue || m.users_count) } ? this_month : this_month.prev_month
    current = metrics.select { |m| m.month == month }
    previous = metrics.select { |m| m.month == month.prev_month }.index_by(&:post_id)

    reviews = diagnoses.filter_map { |d| app_data(d) }.select { |a| a['rating_count'] }
    review_count = reviews.sum { |a| a['rating_count'].to_i }
    rated = reviews.select { |a| a['rating'] && a['rating_count'].to_i.positive? }
    average = if rated.any?
                (rated.sum { |a| a['rating'].to_f * a['rating_count'].to_i } / rated.sum { |a| a['rating_count'].to_i }).round(1)
              end

    {
      month: month,
      revenue: sum_of(current, :revenue),
      revenue_change: total_change(current, previous, :revenue),
      users_count: sum_of(current, :users_count),
      users_change: total_change(current, previous, :users_count),
      reviews_count: reviews.any? ? review_count : nil,
      rating_average: average
    }
  end

  def sum_of(rows, attr)
    values = rows.filter_map(&attr)
    values.any? ? values.sum : nil
  end

  # 両方の月に数字があるプロダクトだけで、増減を比べる
  def total_change(current, previous, attr)
    pairs = current.filter_map do |m|
      before = previous[m.post_id]&.public_send(attr)
      after = m.public_send(attr)
      [before, after] if before && after
    end
    return nil if pairs.empty?

    ProductMetric.change_percent(pairs.sum(&:first), pairs.sum(&:last))
  end

  def app_data(diagnosis)
    signals = diagnosis&.signals
    app = signals.is_a?(Hash) ? signals['app'] : nil
    app.is_a?(Hash) ? app : nil
  end

  def product_json(post, summary, rows, diagnosis, months)
    app = app_data(diagnosis) || {}
    revenue_by_month = rows.to_h { |m| [m.month, m.revenue] }
    {
      id: post.id,
      title: post.title,
      product_type: post.product_type,
      genre: app['genre'],
      icon_url: apple_image_url(app['icon_url']),
      can_diagnose: (post.ios_app? && post.app_store_url.present?) || (post.web_service? && post.web_url.present?),
      metrics: summary && {
        month: summary[:month], revenue: summary[:revenue], revenue_change: summary[:revenue_change],
        users_count: summary[:users_count], users_change: summary[:users_change]
      },
      revenue_history: months.map { |m| { month: m, revenue: revenue_by_month[m] } },
      reviews: post.ios_app? && app['rating_count'] ? { count: app['rating_count'].to_i, average: app['rating']&.to_f&.round(1) } : nil,
      diagnosis: diagnosis_json(diagnosis)
    }
  end

  def diagnosis_json(diagnosis)
    return nil unless diagnosis

    finding = Array(diagnosis.result.is_a?(Hash) ? diagnosis.result['findings'] : nil).first
    completed_at = diagnosis.completed_at || diagnosis.updated_at
    {
      token: diagnosis.token,
      completed_at: completed_at,
      next_action: finding && (finding['suggestion'].presence || finding['title']),
      finding_title: finding&.dig('title'),
      stale: completed_at < STALE_DAYS.days.ago
    }
  end

  def consultation_json(consultation)
    context = consultation.context.is_a?(Hash) ? consultation.context : {}
    {
      id: consultation.id,
      title: consultation.title,
      status: consultation.status,
      answers_count: consultation.answers_count,
      created_at: consultation.created_at,
      app_name: context['app_name']
    }
  end
end

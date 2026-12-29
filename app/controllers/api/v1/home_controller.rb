# ホーム画面の「プロダクト」タブ。投稿ごとに、売上・ユーザー数・レビュー数をまとめて返す。
class Api::V1::HomeController < ApplicationController
  include CardUrls

  LIMIT = 30
  NEW_DAYS = 7          # 投稿から7日以内は「新着」
  UPDATED_DAYS = 14     # App Storeでの更新から14日以内は「アップデート」
  REVENUE_UP_MIN = 10   # 売上が前の月より10%以上増えたら「売上 +◯%」

  # GET /api/v1/home/products
  def products
    posts = Post.visible_to(current_user).includes(:user).order(published_at: :desc, id: :desc).limit(LIMIT).to_a
    ids = posts.map(&:id)
    metrics = ProductMetric.summaries_for(ids)
    apps = latest_app_data(ids)
    reactions = Reaction.where(post_id: ids).group(:post_id).count
    comments = Comment.where(post_id: ids).group(:post_id).count

    cards = posts.map do |post|
      product_json(post, metrics[post.id], apps[post.id] || {}, reactions[post.id].to_i, comments[post.id].to_i)
    end
    render json: { status: 200, products: cards }
  end

  private

  # 投稿ごとに、いちばん新しい診断で集めたApp Storeの公開データ（アイコン・評価の数など）
  def latest_app_data(post_ids)
    latest_ids = Diagnosis.succeeded.where(post_id: post_ids, target_kind: 'ios_app').group(:post_id).maximum(:id).values
    Diagnosis.where(id: latest_ids).select(:id, :post_id, :signals).each_with_object({}) do |diagnosis, map|
      app = diagnosis.signals.is_a?(Hash) ? diagnosis.signals['app'] : nil
      map[diagnosis.post_id] = app if app.is_a?(Hash)
    end
  end

  def product_json(post, metric, app, reactions_count, comments_count)
    owner = current_user.present? && post.user_id == current_user.id
    # 売上を非公開にしている投稿は、本人以外には数字を見せない
    revenue_visible = post.revenue_public || owner
    image_url, image_kind = card_image(post, app)

    {
      id: post.id,
      title: post.title,
      description: post.description.to_s.truncate(140),
      product_type: post.product_type,
      genre: app['genre'],
      icon_url: apple_image_url(app['icon_url']),
      image_url: image_url,
      image_kind: image_kind,
      published_at: post.published_at,
      user: { id: post.user.id, name: post.user.name, remote_avatar_url: post.user.remote_avatar_url },
      reactions_count: reactions_count,
      comments_count: comments_count,
      metrics: {
        month: metric&.dig(:month),
        revenue: revenue_visible ? metric&.dig(:revenue) : nil,
        revenue_hidden: !post.revenue_public,
        revenue_change: revenue_visible ? metric&.dig(:revenue_change) : nil,
        users_count: metric&.dig(:users_count),
        users_change: metric&.dig(:users_change),
        # 外部サービスとの連携で確かめた数字か。今は本人の入力だけなので常に false。
        verified: false
      },
      reviews: reviews_json(post, app),
      highlight: highlight_for(post, metric, app, revenue_visible)
    }
  end

  # 投稿に画像があればそれを、なければApp Storeの1枚目の画面画像を使う
  def card_image(post, app)
    uploaded = post.image_url.present? ? post.image_url.url : Array(post.additional_images).first
    url = absolute_upload_url(uploaded)
    return [url, 'upload'] if url

    screenshot = apple_image_url(Array(app['screenshot_urls']).first)
    screenshot ? [screenshot, 'app_store'] : [nil, nil]
  end

  def reviews_json(post, app)
    return nil unless post.ios_app? && app['rating_count']

    { count: app['rating_count'].to_i, average: app['rating']&.to_f&.round(1) }
  end

  def highlight_for(post, metric, app, revenue_visible)
    change = metric&.dig(:revenue_change)
    if revenue_visible && change && change >= REVENUE_UP_MIN
      return { kind: 'revenue_up', label: "売上 +#{change}%" }
    end
    return { kind: 'new', label: '新着' } if post.published_at && post.published_at >= NEW_DAYS.days.ago

    released = parse_time(app['current_version_release_date'])
    return { kind: 'updated', label: 'アップデート' } if post.ios_app? && released && released >= UPDATED_DAYS.days.ago

    nil
  end

  def parse_time(value)
    Time.zone.parse(value.to_s)
  rescue ArgumentError
    nil
  end
end

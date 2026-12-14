class Api::V1::DiagnosesController < ApplicationController
  # 回数の上限（AIの費用と外部サイトへの負荷を抑えるため）
  ANONYMOUS_LIMIT_PER_HOUR = 3
  USER_LIMIT_PER_DAY = 10

  # POST /api/v1/diagnoses
  # { url: "https://..." } でURLを診断する（ログイン不要）。
  # { post_id: 1 } で自分の投稿に登録したURLを診断する（ログイン必須）。
  def create
    post = nil
    if params[:post_id].present?
      return require_login unless logged_in?

      post = current_user.posts.find_by(id: params[:post_id])
      return render_error('投稿が見つかりません', :not_found) unless post

      target = Diagnostics::Target.from_post(post)
      return render_error('投稿にApp StoreかWebサービスのURLを登録してください', :unprocessable_entity) unless target
    else
      target = Diagnostics::Target.from_url(params[:url])
    end

    existing = Diagnosis.in_progress_for(kind: target.kind, key: target.key) ||
               Diagnosis.reusable_for(kind: target.kind, key: target.key)
    if existing
      render json: { diagnosis: existing.as_api_json, reused: true }, status: :ok
      return
    end

    return render_error(rate_limit_message, :too_many_requests) if rate_limited?

    diagnosis = Diagnosis.create!(
      post: post,
      user: current_user,
      target_kind: target.kind,
      target_key: target.key,
      target_url: target.url,
      requester_digest: requester_digest
    )
    DiagnosisJob.perform_later(diagnosis.id)

    render json: { diagnosis: diagnosis.as_api_json, reused: false }, status: :accepted
  rescue Diagnostics::Target::InvalidUrl => e
    render_error(e.message, :unprocessable_entity)
  end

  # GET /api/v1/diagnoses/:token
  # 推測できないトークンを知っている人だけが見られる
  def show
    diagnosis = Diagnosis.find_by(token: params[:id].to_s)
    return render_error('診断結果が見つかりません', :not_found) unless diagnosis

    render json: { diagnosis: diagnosis.as_api_json }
  end

  # GET /api/v1/posts/:post_id/diagnoses/latest （投稿者本人のみ）
  def latest
    return require_login unless logged_in?

    post = current_user.posts.find_by(id: params[:post_id])
    return render_error('投稿が見つかりません', :not_found) unless post

    diagnosis = post.diagnoses.order(created_at: :desc).first
    render json: { diagnosis: diagnosis&.as_api_json }
  end

  private

  def rate_limited?
    if current_user
      current_user.diagnoses.where('created_at >= ?', 24.hours.ago).count >= USER_LIMIT_PER_DAY
    else
      Diagnosis.where(requester_digest: requester_digest, user_id: nil)
               .where('created_at >= ?', 1.hour.ago).count >= ANONYMOUS_LIMIT_PER_HOUR
    end
  end

  def rate_limit_message
    if current_user
      "診断は1日#{USER_LIMIT_PER_DAY}回までです。明日またお試しください。"
    else
      "ログインせずに使える診断は1時間に#{ANONYMOUS_LIMIT_PER_HOUR}回までです。ログインすると回数が増えます。"
    end
  end

  # IPアドレスはそのまま保存せず、秘密の値と合わせたハッシュにする
  def requester_digest
    OpenSSL::HMAC.hexdigest('SHA256', Rails.application.secret_key_base, request.remote_ip.to_s)
  end

  def render_error(message, status)
    render json: { error: message }, status: status
  end
end

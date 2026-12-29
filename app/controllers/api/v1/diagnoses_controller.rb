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

    existing = reusable_for_requester(target)
    if existing
      render json: { diagnosis: diagnosis_json(existing), reused: true }, status: :ok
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

    render json: { diagnosis: diagnosis_json(diagnosis), reused: false }, status: :accepted
  rescue Diagnostics::Target::InvalidUrl => e
    render_error(e.message, :unprocessable_entity)
  end

  # GET /api/v1/diagnoses/:token
  # 推測できないトークンで探す。非公開の結果は本人だけが見られる
  def show
    diagnosis = Diagnosis.find_by(token: params[:id].to_s)
    return render_error('診断結果が見つかりません', :not_found) unless diagnosis&.viewable_by?(current_user)

    render json: { diagnosis: diagnosis_json(diagnosis) }
  end

  # PATCH /api/v1/diagnoses/:token { visibility: "public" | "private" }
  # 公開するかは本人が選ぶ。持ち主のいない診断は、ここで自分のものとして引き取る
  def update
    return require_login unless logged_in?

    diagnosis = Diagnosis.find_by(token: params[:id].to_s)
    return render_error('診断結果が見つかりません', :not_found) unless diagnosis&.editable_by?(current_user)

    visibility = params[:visibility].to_s
    unless Diagnosis::SHAREABLE_VISIBILITIES.include?(visibility)
      return render_error('公開設定は「公開」か「非公開」を選んでください', :unprocessable_entity)
    end
    if visibility == 'public' && diagnosis.status != 'succeeded'
      return render_error('診断が終わってから公開できます', :unprocessable_entity)
    end

    diagnosis.user ||= current_user
    diagnosis.update!(visibility: visibility)
    render json: { diagnosis: diagnosis_json(diagnosis) }
  end

  # GET /api/v1/posts/:post_id/diagnoses/latest （投稿者本人のみ）
  def latest
    return require_login unless logged_in?

    post = current_user.posts.find_by(id: params[:post_id])
    return render_error('投稿が見つかりません', :not_found) unless post

    diagnosis = post.diagnoses.order(created_at: :desc).first
    render json: { diagnosis: diagnosis && diagnosis_json(diagnosis) }
  end

  private

  # 同じURLの診断が最近あれば使い回す（AIの費用と外部への負荷を抑える）。
  # 持ち主が違うときは、結果を依頼した人用に複製する。他人の非公開の診断をそのまま見せないため。
  # 診断中で複製できないときは使い回さない。
  def reusable_for_requester(target)
    existing = Diagnosis.in_progress_for(kind: target.kind, key: target.key) ||
               Diagnosis.reusable_for(kind: target.kind, key: target.key)
    return nil unless existing
    return existing if existing.user_id == current_user&.id

    existing.status == 'succeeded' ? existing.copy_for(current_user) : nil
  end

  def diagnosis_json(diagnosis)
    json = diagnosis.as_api_json(viewer: current_user)
    json[:share_url] = diagnosis.visibility == 'public' ? "#{request.base_url}/share/diagnoses/#{diagnosis.token}" : nil
    json
  end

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

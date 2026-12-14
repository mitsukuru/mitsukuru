class Api::V1::AuthController < ApplicationController
  # 認証状態だけを返す。アクセストークンやセッションの中身は返さない。
  def status
    render json: {
      authenticated: logged_in?,
      current_user: current_user&.public_profile,
      github_connected: current_user.present? &&
        current_user.authentications.where(provider: 'github').where.not(access_token: [nil, '']).exists?
    }
  end

  # OAuthコールバックで渡した一度きりのコードを、ユーザー情報と api_token に交換する。
  def exchange
    user = LoginCode.consume(params[:code])

    unless user
      render json: { error: 'invalid_code', message: 'ログインコードが無効か、有効期限が切れています' },
             status: :unauthorized
      return
    end

    render json: {
      user: user.public_profile.merge(
        email: user.email,
        onboarding_completed: user.onboarding_completed,
        api_token: user.api_token
      )
    }
  end

  def logout
    current_user&.regenerate_api_token!
    reset_session
    render json: { success: true, message: 'ログアウトしました' }
  end
end

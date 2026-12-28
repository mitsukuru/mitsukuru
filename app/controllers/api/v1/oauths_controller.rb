class Api::V1::OauthsController < ApplicationController
  SUPPORTED_PROVIDERS = %w[github].freeze

  def oauth
    provider = params[:provider]

    if logged_in?
      render json: {
        redirect_to: frontend_url('/home'),
        message: '既にログインしています'
      }
      return
    end

    unless SUPPORTED_PROVIDERS.include?(provider)
      render json: {
        error: 'unsupported_provider',
        message: "サポートされていないプロバイダーです: #{provider}"
      }, status: :bad_request
      return
    end

    login_at(provider)
  rescue StandardError => e
    Rails.logger.error "OAuth開始エラー (#{provider}): #{e.class}"
    render json: {
      error: 'oauth_start_failed',
      message: 'OAuth認証の開始に失敗しました'
    }, status: :internal_server_error
  end

  # GitHubからのコールバック。
  # api_token をURLに載せず、一度だけ使える短命のコードを渡してリダイレクトする。
  # フロントエンドはコードを POST /api/v1/auth/exchange でユーザー情報と交換する。
  def callback
    provider = params[:provider]

    @user = login_from(provider)
    new_user = @user.nil?
    @user = create_from(provider) if new_user

    unless @user&.persisted?
      handle_oauth_error('ユーザー作成に失敗しました', provider)
      return
    end

    reset_session
    session[:user_id] = @user.id
    save_github_access_token(@user, provider)

    code = LoginCode.issue_for(@user)
    path = new_user || !@user.onboarding_completed ? '/onboarding' : '/auth/loading'
    redirect_to "#{frontend_url(path)}?#{{ code: code }.to_query}", allow_other_host: true
  rescue ActiveRecord::RecordInvalid
    handle_oauth_error('ユーザーデータの保存に失敗しました', provider)
  rescue StandardError => e
    message =
      case e.class.name
      when 'Sorcery::External::Providers::ExternalProvider::UnauthorizedError' then 'OAuth認証が拒否されました'
      when 'Sorcery::External::Providers::ExternalProvider::MissingEmailError' then 'メールアドレスの取得に失敗しました'
      else '予期しないエラーが発生しました'
      end
    handle_oauth_error(message, provider, e)
  end

  private

  def handle_oauth_error(message, provider, exception = nil)
    error_id = SecureRandom.uuid
    Rails.logger.error "[#{error_id}] OAuth認証エラー (#{provider}): #{message}#{" (#{exception.class})" if exception}"

    query = { error: 'oauth_failed', message: message, error_id: error_id }.to_query
    redirect_to "#{frontend_url('/sign_in')}?#{query}", allow_other_host: true
  end

  # Sorceryが取得したアクセストークンを保存する。トークンはログに出さない。
  def save_github_access_token(user, provider)
    return unless provider == 'github'

    access_token = @access_token&.token if defined?(@access_token)
    access_token ||= @user_hash&.dig('credentials', 'token') || @user_hash&.dig(:credentials, :token)
    auth = user.authentications.find_by(provider: provider)

    if auth && access_token.present?
      auth.update!(access_token: access_token)
    else
      Rails.logger.warn "GitHubアクセストークンを保存できませんでした: user_id=#{user.id}"
    end
  rescue StandardError => e
    Rails.logger.error "GitHubアクセストークン保存エラー: #{e.class}"
  end
end

class ApplicationController < ActionController::Base
  # Skip CSRF for API endpoints (this is an API-only app)
  skip_before_action :verify_authenticity_token

  helper_method :current_user, :logged_in?

  protected

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = authenticate_user
  end

  # Authorization: Bearer <api_token> を優先し、なければセッションで認証する。
  # トークンやその一部はログに出さない。
  def authenticate_user
    bearer = request.headers['Authorization'].to_s[/\ABearer\s+(.+)\z/, 1]
    if bearer.present?
      user = User.find_by_api_token(bearer)
      return user if user
    end

    User.find_by(id: session[:user_id]) if session[:user_id].present?
  end

  def logged_in?
    current_user.present?
  end

  def require_login
    return if logged_in?

    render json: {
      error: 'authentication_required',
      message: 'ログインが必要です'
    }, status: :unauthorized
  end

  # フロントエンドのURL。環境変数 FRONTEND_URL を優先し、
  # なければ credentials（frontend.development.base_url）、最後に開発用の既定値を使う。
  def frontend_base_url
    ENV['FRONTEND_URL'].presence ||
      Rails.application.credentials.dig(:frontend, :development, :base_url).presence ||
      'http://localhost:5173'
  end

  def frontend_url(path = '')
    "#{frontend_base_url}#{path}"
  end
end

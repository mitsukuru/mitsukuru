class Api::V1::GithubController < ApplicationController
  before_action :require_login

  # ログイン中のユーザー自身の公開リポジトリを返す。
  # 以前はサーバー共通の GITHUB_TOKEN で /user/repos を呼んでいたため、
  # どのユーザーにもトークン所有者（運営者）のリポジトリが見えていた。
  def repositories
    render json: { repositories: GithubRepositories.new(current_user).list }
  rescue GithubRepositories::FetchError => e
    Rails.logger.error "GitHub repositories fetch error: #{e.message}"
    render json: { error: 'GitHubリポジトリの取得に失敗しました' }, status: :bad_gateway
  end
end

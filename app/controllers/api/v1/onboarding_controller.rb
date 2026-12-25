class Api::V1::OnboardingController < ApplicationController
  # ログイン必須。リクエストの user_id からユーザーを決めることはしない（なりすまし防止）。
  before_action :require_login
  
  # 自分の公開リポジトリをGitHubから取って返す（以前は固定のダミーデータだった）
  def get_repositories
    render json: { repositories: GithubRepositories.new(current_user).list }
  rescue GithubRepositories::FetchError => e
    Rails.logger.error "Onboarding repositories fetch error: #{e.message}"
    render json: { error: 'GitHubリポジトリの取得に失敗しました。時間をおいて再度お試しください' }, status: :bad_gateway
  end

  # 選んだリポジトリから最初の投稿を作る。
  # 画面から送られたリポジトリ名やURLは使わず、IDでGitHubから取り直した情報を使う
  # （任意のURLや他人のリポジトリを自分のものとして登録させないため）。
  def complete_onboarding
    repository_id = params.dig(:repository, :id)
    if repository_id.blank?
      render json: { error: 'リポジトリを選んでください' }, status: :bad_request
      return
    end

    repository = GithubRepositories.new(current_user).find(repository_id)
    unless repository
      render json: { error: '選んだリポジトリが見つかりません（自分の公開リポジトリを選んでください）' }, status: :unprocessable_entity
      return
    end

    post = nil
    ActiveRecord::Base.transaction do
      post = current_user.posts.create!(
        title: repository[:name],
        description: repository[:description].presence || "#{repository[:name]}の開発プロジェクト",
        body: generate_post_body(repository),
        repository_name: repository[:name],
        repository_url: repository[:html_url],
        repository_description: repository[:description]
      )
      current_user.update!(onboarding_completed: true)
    end

    render json: {
      message: 'オンボーディングが完了しました',
      post: { id: post.id, title: post.title, description: post.description }
    }
  rescue GithubRepositories::FetchError => e
    Rails.logger.error "Onboarding repository lookup error: #{e.message}"
    render json: { error: 'GitHubリポジトリの確認に失敗しました。時間をおいて再度お試しください' }, status: :bad_gateway
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: "投稿を作成できませんでした: #{e.record.errors.full_messages.join('、')}" }, status: :unprocessable_entity
  end

  private
  
  def generate_post_body(repository_data)
    language = repository_data[:language] || 'プログラミング言語'
    
    body = "## プロジェクト概要\n"
    body += repository_data[:description] ? "#{repository_data[:description]}\n\n" : "個人開発プロジェクトです。\n\n"
    
    body += "## 技術スタック\n"
    body += "- #{language}\n"
    body += "- その他の技術スタック\n\n"
    
    body += "## 主な機能\n"
    body += "- 機能1\n"
    body += "- 機能2\n"
    body += "- 機能3\n\n"
    
    body += "[GitHub](#{repository_data[:html_url]})"
    
    body
  end
end

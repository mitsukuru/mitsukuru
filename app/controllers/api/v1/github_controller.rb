require 'net/http'
require 'uri'
require 'json'

class Api::V1::GithubController < ApplicationController
  before_action :require_login

  # ログイン中のユーザー自身の公開リポジトリを返す。
  # 以前はサーバー共通の GITHUB_TOKEN で /user/repos を呼んでいたため、
  # どのユーザーにもトークン所有者（運営者）のリポジトリが見えていた。
  def repositories
    login = current_user.name
    if login.blank?
      render json: { error: 'GitHubのユーザー名が見つかりません' }, status: :unprocessable_entity
      return
    end

    uri = URI("https://api.github.com/users/#{ERB::Util.url_encode(login)}/repos")
    uri.query = URI.encode_www_form(type: 'owner', sort: 'updated', per_page: 100)

    request = Net::HTTP::Get.new(uri)
    request['Accept'] = 'application/vnd.github+json'
    request['User-Agent'] = 'Mitsukuru-App'
    token = current_user.authentications.find_by(provider: 'github')&.access_token
    request['Authorization'] = "Bearer #{token}" if token.present?

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
      http.request(request)
    end

    unless response.code == '200'
      Rails.logger.error "GitHub API Error: #{response.code}"
      render json: { error: 'GitHubリポジトリの取得に失敗しました' }, status: :bad_gateway
      return
    end

    repo_data = JSON.parse(response.body).reject { |repo| repo['private'] }.map do |repo|
      {
        id: repo['id'],
        name: repo['name'],
        full_name: repo['full_name'],
        description: repo['description'],
        html_url: repo['html_url'],
        language: repo['language'],
        stargazers_count: repo['stargazers_count'],
        forks_count: repo['forks_count'],
        updated_at: repo['updated_at'],
        created_at: repo['created_at'],
        topics: repo['topics'] || []
      }
    end

    render json: { repositories: repo_data }
  rescue StandardError => e
    Rails.logger.error "Repository fetch error: #{e.class}"
    render json: { error: 'リポジトリの取得中にエラーが発生しました' }, status: :internal_server_error
  end
end

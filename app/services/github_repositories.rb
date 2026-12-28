require 'net/http'
require 'json'

# ログイン中のユーザー自身の公開リポジトリを GitHub API から取る。
# オンボーディングと投稿作成の両方で使う。
class GithubRepositories
  class FetchError < StandardError; end

  API_BASE = 'https://api.github.com'.freeze
  USER_AGENT = 'Mitsukuru-App'.freeze

  # 通信部分。テストでは差し替える。(uri, headers) を受け取り [ステータスコード文字列, 本文] を返す
  class_attribute :fetcher, default: lambda { |uri, headers|
    request = Net::HTTP::Get.new(uri)
    headers.each { |key, value| request[key] = value }
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
      http.request(request)
    end
    [response.code, response.body]
  }

  def initialize(user)
    @user = user
  end

  def list
    login = @user.name
    raise FetchError, 'GitHubのユーザー名が見つかりません' if login.blank?

    uri = URI("#{API_BASE}/users/#{ERB::Util.url_encode(login)}/repos")
    uri.query = URI.encode_www_form(type: 'owner', sort: 'updated', per_page: 100)

    code, body = fetcher.call(uri, headers)
    raise FetchError, "GitHub APIがエラーを返しました（HTTP #{code}）" unless code.to_s == '200'

    JSON.parse(body).reject { |repo| repo['private'] }.map { |repo| serialize(repo) }
  rescue JSON::ParserError
    raise FetchError, 'GitHub APIの応答の形式が正しくありません'
  rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
    raise FetchError, "GitHubに接続できませんでした（#{e.class}）"
  end

  # 画面から送られた値は信用せず、GitHubから取り直した一覧の中から探す
  def find(id)
    list.find { |repo| repo[:id] == id.to_i }
  end

  private

  def headers
    headers = { 'Accept' => 'application/vnd.github+json', 'User-Agent' => USER_AGENT }
    token = @user.authentications.find_by(provider: 'github')&.access_token
    headers['Authorization'] = "Bearer #{token}" if token.present?
    headers
  end

  def serialize(repo)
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
end

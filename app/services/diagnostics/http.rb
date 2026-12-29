require 'net/http'
require 'json'

module Diagnostics
  # 診断で外部からデータを取るときの通信。テストでは差し替えられるようにしている。
  class Http
    class FetchError < StandardError; end

    USER_AGENT = 'MitsukuruDiagnosis/1.0 (+https://github.com/mitsukuru/mitsukuru)'.freeze
    MAX_BODY_BYTES = 2 * 1024 * 1024
    OPEN_TIMEOUT = 5
    READ_TIMEOUT = 10

    Response = Struct.new(:status, :headers, :body, :final_url, :elapsed_ms, keyword_init: true)

    MAX_JSON_REDIRECTS = 3
    # JSONの取得で転送を許すホスト（Appleの公開API: itunes.apple.com など）
    APPLE_HOSTS = /(\A|\.)apple\.com\z/

    def initialize(json_redirect_hosts: APPLE_HOSTS)
      @json_redirect_hosts = json_redirect_hosts
    end

    # 決まったAPI（Appleの公開エンドポイント）からJSONを取る。
    # Appleは別のURLへ転送することがあるため、転送先が許可したホストなら追いかける。
    def get_json(url, redirects_left: MAX_JSON_REDIRECTS)
      uri = URI(url)
      request = Net::HTTP::Get.new(uri)
      request['User-Agent'] = USER_AGENT
      request['Accept'] = 'application/json'

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https',
                                 open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.request(request)
      end

      if response.is_a?(Net::HTTPRedirection)
        raise FetchError, '転送が多すぎます' unless redirects_left.positive?

        location = URI.join(uri.to_s, response['location'].to_s)
        unless location.host.to_s.match?(@json_redirect_hosts) && %w[https http].include?(location.scheme) &&
               (location.scheme == 'https' || uri.scheme == 'http')
          raise FetchError, "想定外の転送先です（#{location.host}）"
        end

        return get_json(location.to_s, redirects_left: redirects_left - 1)
      end
      raise FetchError, "HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)
    rescue JSON::ParserError
      raise FetchError, '応答の形式が正しくありません'
    rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
      raise FetchError, "通信エラー（#{e.class}）"
    end

    # ユーザーが指定したWebページを取る。
    # 社内ネットワークやクラウドのメタデータなど、公開されていないアドレスには接続しない（SSRF対策）。
    def get_web_page(url)
      body = +''
      final_url = url
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      response = SsrfFilter.get(
        url,
        max_redirects: 5,
        headers: { 'User-Agent' => USER_AGENT, 'Accept' => 'text/html,application/xhtml+xml' },
        http_options: { open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT },
        # リダイレクトのたびに呼ばれる。最後に送ったリクエストのURLを、実際に取得したURLとして残す
        # （SsrfFilter は接続先をIPに置き換えるため、ホスト名は Host ヘッダーから取る）
        request_proc: ->(req) { final_url = "#{req.uri.scheme}://#{req['host']}#{req.path}" }
      ) do |res|
        body = +''
        res.read_body do |chunk|
          body << chunk
          raise FetchError, 'ページが大きすぎます（2MBまで）' if body.bytesize > MAX_BODY_BYTES
        end
      end
      elapsed_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round

      Response.new(status: response.code.to_i, headers: response.each_header.to_h,
                   body: body.force_encoding(Encoding::UTF_8).scrub, final_url: final_url, elapsed_ms: elapsed_ms)
    rescue SsrfFilter::PrivateIPAddress
      raise FetchError, '公開されていないアドレスのため取得できません'
    rescue SsrfFilter::UnresolvedHostname
      raise FetchError, 'ドメインが見つかりません'
    rescue SsrfFilter::TooManyRedirects
      raise FetchError, 'リダイレクトが多すぎます'
    rescue SsrfFilter::Error => e
      raise FetchError, "URLを取得できません（#{e.class.name.demodulize}）"
    rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
      raise FetchError, "通信エラー（#{e.class}）"
    end
  end
end

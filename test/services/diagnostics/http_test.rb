require "test_helper"
require "socket"
require "minitest/mock"

# 実際の通信部分（SsrfFilter 経由のページ取得）を、テスト内だけのローカルサーバーで確かめる
class Diagnostics::HttpTest < ActiveSupport::TestCase
  setup do
    @server = TCPServer.new('127.0.0.1', 0)
    @port = @server.addr[1]
    @thread = Thread.new { serve }
    # 外部の通信設定（プロキシ）を使わず、ローカルサーバーに直接つなぐ
    @saved_proxy_env = %w[http_proxy HTTP_PROXY https_proxy HTTPS_PROXY].to_h { |k| [k, ENV.delete(k)] }
  end

  teardown do
    @saved_proxy_env.each { |k, v| ENV[k] = v if v }
    @thread.kill
    @server.close
  end

  test "転送を追いかけて、最後に取得したURLを記録する" do
    response = allow_loopback { Diagnostics::Http.new.get_web_page("http://127.0.0.1:#{@port}/start") }

    assert_equal 200, response.status
    assert_equal "http://127.0.0.1:#{@port}/final?x=1", response.final_url
    assert_includes response.body, 'final page'
  end

  test "公開されていないアドレスには接続しない" do
    error = assert_raises(Diagnostics::Http::FetchError) do
      Diagnostics::Http.new.get_web_page("http://127.0.0.1:#{@port}/start")
    end
    assert_match '公開されていないアドレス', error.message
  end

  private

  # このテストのためだけに、ローカルアドレスへの接続を許可する
  def allow_loopback(&block)
    SsrfFilter.stub(:unsafe_ip_address?, false, &block)
  end

  def serve
    loop do
      client = @server.accept
      request_line = client.gets.to_s
      while (line = client.gets) && line != "\r\n"; end
      path = request_line.split[1]
      if path == '/start'
        client.write "HTTP/1.1 301 Moved Permanently\r\nLocation: /final?x=1\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
      else
        body = '<html><body>final page</body></html>'
        client.write "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}"
      end
      client.close
    end
  rescue IOError, Errno::EBADF
    nil
  end
end

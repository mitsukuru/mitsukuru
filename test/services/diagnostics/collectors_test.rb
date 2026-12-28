require "test_helper"

class Diagnostics::CollectorsTest < ActiveSupport::TestCase
  test "App Storeのアプリ情報とレビューを集める" do
    signals = Diagnostics::IosCollector.new('1234567890', http: DiagnosticsTestHelper::FakeHttp.new).call

    assert_equal 'サンプル家計簿', signals.dig('app', 'name')
    assert_equal 'Finance', signals.dig('app', 'genre')
    assert_equal 2, signals.dig('app', 'screenshot_count')
    assert_equal 5, signals.dig('reviews', 'fetched_count')
    assert_equal 3, signals.dig('reviews', 'low_rating_count')
  end

  test "数字でないアプリIDは受け付けない" do
    assert_raises(Diagnostics::IosCollector::InvalidAppId) do
      Diagnostics::IosCollector.new('12a', http: DiagnosticsTestHelper::FakeHttp.new)
    end
  end

  test "Webページから売り方と技術の手がかりを集める" do
    http = DiagnosticsTestHelper::FakeHttp.new(headers: { 'x-content-type-options' => 'nosniff' })
    signals = Diagnostics::WebCollector.new('https://example.com', http: http).call
    page = signals['page']
    tech = signals['technical']

    assert_equal 'Sample Todo - 個人開発のタスク管理サービス', page['title']
    assert_nil page['meta_description']
    assert_equal [], page['h1']
    assert_equal false, page['has_viewport']
    assert_equal 3, page['image_count']
    assert_equal 2, page['images_missing_alt'] # alt="" は装飾画像として数えない
    assert_equal [], page['cta_texts']         # <script> 内の文字は数えない
    assert tech['https']
    assert_includes tech['security_headers_present'], 'X-Content-Type-Options'
    assert_includes tech['security_headers_missing'], 'Content-Security-Policy'
  end

  test "http:// で入力されても https:// へ転送されていればHTTPS配信として扱う" do
    redirected = DiagnosticsTestHelper::FakeHttp.new(final_url: 'https://example.com/')
    signals = Diagnostics::WebCollector.new('http://example.com', http: redirected).call
    tech = signals['technical']
    assert tech['https']
    assert_equal 'https://example.com/', tech['final_url']
    assert_not_includes Diagnostics::Findings.new(signals).call.map { |f| f['id'] }, 'web_no_https'

    plain = DiagnosticsTestHelper::FakeHttp.new
    assert_not Diagnostics::WebCollector.new('http://example.com', http: plain).call.dig('technical', 'https')
  end

  test "HTMLでないページやエラーのページは診断しない" do
    not_found = DiagnosticsTestHelper::FakeHttp.new(status: 404)
    assert_raises(Diagnostics::WebCollector::PageError) do
      Diagnostics::WebCollector.new('https://example.com', http: not_found).call
    end

    json = DiagnosticsTestHelper::FakeHttp.new(headers: { 'content-type' => 'application/json' })
    assert_raises(Diagnostics::WebCollector::PageError) do
      Diagnostics::WebCollector.new('https://example.com', http: json).call
    end
  end
end

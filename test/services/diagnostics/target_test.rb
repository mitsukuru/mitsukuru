require "test_helper"

class Diagnostics::TargetTest < ActiveSupport::TestCase
  test "App StoreのURLはiOSアプリとして扱う" do
    target = Diagnostics::Target.from_url('https://apps.apple.com/jp/app/some/id42?l=ja')
    assert_equal 'ios_app', target.kind
    assert_equal '42', target.key
  end

  test "WebのURLは正規化して同じ対象とみなす" do
    a = Diagnostics::Target.from_url(' HTTPS://Example.COM/pricing/#top ')
    b = Diagnostics::Target.from_url('https://example.com/pricing')
    assert_equal 'web_service', a.kind
    assert_equal b.key, a.key
  end

  test "http(s)以外や認証情報つきのURLは受け付けない" do
    ['javascript:alert(1)', 'ftp://example.com', 'not a url', 'https://user:pass@example.com', ''].each do |bad|
      assert_raises(Diagnostics::Target::InvalidUrl, bad) { Diagnostics::Target.from_url(bad) }
    end
  end

  test "投稿から対象を決める" do
    post = posts(:one)
    assert_nil Diagnostics::Target.from_post(post)

    post.update!(product_type: 'ios_app', app_store_url: 'https://apps.apple.com/app/id77')
    assert_equal ['ios_app', '77'], Diagnostics::Target.from_post(post).then { |t| [t.kind, t.key] }
  end
end

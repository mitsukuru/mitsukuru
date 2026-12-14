require "test_helper"

class PostTest < ActiveSupport::TestCase
  def build_post(attrs = {})
    users(:one).posts.build({ title: 'App', description: 'desc', body: 'body' }.merge(attrs))
  end

  test "種類を指定しなければ「その他」になる" do
    post = build_post
    assert post.valid?, post.errors.full_messages.inspect
    assert_equal 'other', post.product_type
    assert_nil post.diagnosis_target
  end

  test "iOSアプリはApp StoreのURLが必須で、アプリIDを取り出す" do
    post = build_post(product_type: 'ios_app')
    assert_not post.valid?
    assert post.errors[:app_store_url].any?

    post.app_store_url = ' https://apps.apple.com/jp/app/some-app/id1234567890?l=ja '
    assert post.valid?, post.errors.full_messages.inspect
    assert_equal '1234567890', post.app_store_id
    assert_equal 'https://apps.apple.com/jp/app/some-app/id1234567890?l=ja', post.app_store_url
    assert_equal({ kind: 'ios_app', app_store_id: '1234567890', url: post.app_store_url }, post.diagnosis_target)
  end

  test "国コードや名前のないApp StoreのURLも受け付ける" do
    post = build_post(product_type: 'ios_app', app_store_url: 'https://apps.apple.com/app/id42')
    assert post.valid?, post.errors.full_messages.inspect
    assert_equal '42', post.app_store_id
  end

  test "App Store以外のURLはApp StoreのURLとして受け付けない" do
    post = build_post(product_type: 'ios_app', app_store_url: 'https://example.com/app/id123')
    assert_not post.valid?
    assert post.errors[:app_store_url].any?
  end

  test "WebサービスはhttpかhttpsのURLが必須" do
    post = build_post(product_type: 'web_service')
    assert_not post.valid?

    post.web_url = 'javascript:alert(1)'
    assert_not post.valid?

    post.web_url = 'https://example.com/pricing'
    assert post.valid?, post.errors.full_messages.inspect
    assert_equal({ kind: 'web_service', url: 'https://example.com/pricing' }, post.diagnosis_target)
  end

  test "知らない種類は受け付けない" do
    post = build_post(product_type: 'android_app')
    assert_not post.valid?
    assert post.errors[:product_type].any?
  end

  test "リポジトリURLはGitHubのURLだけを受け付ける" do
    post = posts(:one)

    post.repository_url = ' https://github.com/mitsukuru/mitsukuru '
    assert post.valid?, post.errors.full_messages.inspect
    assert_equal 'https://github.com/mitsukuru/mitsukuru', post.repository_url

    post.repository_url = ''
    assert post.valid?
    assert_nil post.repository_url

    ['javascript:alert(1)', 'https://evil.example.com/mitsukuru/mitsukuru', 'http://github.com/a/b',
     'https://github.com/a/b/../../evil', "https://github.com/a/b\njavascript:alert(1)"].each do |url|
      post.repository_url = url
      assert_not post.valid?, "#{url.inspect} は受け付けない"
    end
  end
end

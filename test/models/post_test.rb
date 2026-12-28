require "test_helper"

class PostTest < ActiveSupport::TestCase
  test "リポジトリURLはGitHubのURLだけを受け付ける" do
    post = posts(:one)

    post.repository_url = ' https://github.com/mitsukuru/mitsukuru '
    assert post.valid?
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

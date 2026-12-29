require "test_helper"

class ContentViewTest < ActiveSupport::TestCase
  setup do
    @org = Organization.create!(name: 'Example Inc.', slug: 'example')
    @recruiter = User.create!(email: 'recruiter@example.com', name: 'recruiter', account_type: 'company')
    @org.organization_memberships.create!(user: @recruiter)
    @post = posts(:one)
  end

  test "企業の人が他人の実績を見たら、誰がどこの企業から見たかを記録する" do
    view = ContentView.record(viewable: @post, viewer: @recruiter)

    assert view.persisted?
    assert_equal @recruiter, view.viewer
    assert_equal @org, view.organization
    assert_equal @post, view.viewable
  end

  test "個人どうしの閲覧や、未ログイン、自分の実績を見たときは記録しない" do
    assert_no_difference 'ContentView.count' do
      assert_nil ContentView.record(viewable: @post, viewer: users(:two))
      assert_nil ContentView.record(viewable: @post, viewer: nil)
      @post.update!(user: @recruiter)
      assert_nil ContentView.record(viewable: @post, viewer: @recruiter)
    end
  end
end

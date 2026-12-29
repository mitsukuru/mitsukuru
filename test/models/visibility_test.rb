require "test_helper"

class VisibilityTest < ActiveSupport::TestCase
  setup do
    @owner = users(:one)
    @other = users(:two)
    @company_user = User.create!(email: 'recruiter@example.com', name: 'recruiter', account_type: 'company')
    org = Organization.create!(name: 'Example Inc.', slug: 'example')
    org.organization_memberships.create!(user: @company_user, role: 'owner')
    @post = posts(:one)
  end

  test "今ある投稿は全体に公開のまま" do
    assert_equal 'public', Post.new.visibility
    assert_equal 'private', Diagnosis.new.visibility
    assert @post.visible_to?(nil)
  end

  test "本人だけ：持ち主しか見られない" do
    @post.update!(visibility: 'private')

    assert @post.visible_to?(@owner)
    assert_not @post.visible_to?(@other)
    assert_not @post.visible_to?(@company_user)
    assert_not @post.visible_to?(nil)
    assert_not_includes Post.visible_to(@other), @post
    assert_includes Post.visible_to(@owner), @post
  end

  test "企業にだけ公開：企業の人と持ち主だけが見られる" do
    @post.update!(visibility: 'companies')

    assert @post.visible_to?(@owner)
    assert @post.visible_to?(@company_user)
    assert_not @post.visible_to?(@other)
    assert_not @post.visible_to?(nil)
    assert_includes Post.visible_to(@company_user), @post
    assert_not_includes Post.visible_to(nil), @post
  end

  test "決められた値以外は保存できない" do
    @post.visibility = 'friends'
    assert_not @post.valid?
  end

  test "企業アカウントでも、組織に所属していなければ企業向けの実績は見られない" do
    loner = User.create!(email: 'loner@example.com', name: 'loner', account_type: 'company')
    @post.update!(visibility: 'companies')

    assert_not loner.company_member?
    assert_not @post.visible_to?(loner)
  end
end

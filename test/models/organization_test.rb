require "test_helper"

class OrganizationTest < ActiveSupport::TestCase
  test "企業は複数人で使え、同じ人を二重に所属させない" do
    org = Organization.create!(name: 'Example Inc.', slug: 'example-inc')
    alice = User.create!(email: 'a@example.com', name: 'a', account_type: 'company')
    bob = User.create!(email: 'b@example.com', name: 'b', account_type: 'company')

    org.organization_memberships.create!(user: alice, role: 'owner')
    org.organization_memberships.create!(user: bob, role: 'member')
    assert_equal 2, org.users.count
    assert alice.company_member?

    duplicate = org.organization_memberships.build(user: alice)
    assert_not duplicate.valid?
  end

  test "URLに使う名前は英小文字・数字・ハイフンだけ" do
    assert_not Organization.new(name: 'x', slug: 'Bad Slug').valid?
    assert Organization.new(name: 'x', slug: 'good-slug-1').valid?
  end

  test "アカウント種別は個人か企業だけ" do
    assert_equal 'individual', User.new.account_type
    user = users(:one)
    user.account_type = 'admin'
    assert_not user.valid?
  end
end

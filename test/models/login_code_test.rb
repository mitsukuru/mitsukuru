require "test_helper"

class LoginCodeTest < ActiveSupport::TestCase
  test "平文のコードは保存せず、ダイジェストだけを保存する" do
    raw = LoginCode.issue_for(users(:one))
    record = LoginCode.order(:id).last

    assert_not_equal raw, record.code_digest
    assert_equal LoginCode.digest(raw), record.code_digest
  end

  test "有効なコードはユーザーを返し、二度目は使えない" do
    raw = LoginCode.issue_for(users(:one))

    assert_equal users(:one), LoginCode.consume(raw)
    assert_nil LoginCode.consume(raw)
  end

  test "期限切れのコードは使えない" do
    raw = LoginCode.issue_for(users(:one))
    travel LoginCode::TTL + 1.second do
      assert_nil LoginCode.consume(raw)
    end
  end

  test "空や不明なコードは nil を返す" do
    assert_nil LoginCode.consume(nil)
    assert_nil LoginCode.consume('')
    assert_nil LoginCode.consume('unknown-code')
  end
end

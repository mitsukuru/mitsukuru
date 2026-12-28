# OAuthコールバック後にフロントエンドへ渡す、一度だけ使える短命のコード。
# 以前は api_token を含むユーザー情報をそのままリダイレクトURLに載せていたため、
# ブラウザ履歴やアクセスログ、Refererからトークンが漏れる恐れがあった。
# 平文のコードは保存せず、SHA-256のダイジェストだけを保存する。
class LoginCode < ApplicationRecord
  TTL = 2.minutes

  belongs_to :user

  def self.issue_for(user)
    raw = SecureRandom.urlsafe_base64(32)
    create!(user: user, code_digest: digest(raw), expires_at: TTL.from_now)
    raw
  end

  # 有効なコードなら使用済みにしてユーザーを返す。無効なら nil。
  def self.consume(raw)
    return nil if raw.blank?

    # トランザクション内で return しない（Railsのバージョンでコミット／ロールバックの扱いが変わるため）
    transaction do
      code = lock.find_by(code_digest: digest(raw))
      if code && code.consumed_at.nil? && code.expires_at > Time.current
        code.update!(consumed_at: Time.current)
        code.user
      end
    end
  end

  def self.digest(raw)
    OpenSSL::Digest::SHA256.hexdigest(raw.to_s)
  end
end

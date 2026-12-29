# 項目ごとの公開範囲。本人（user_id の持ち主）は常に見られる。
#   private   … 本人だけ
#   public    … 全体に公開
#   companies … 企業にだけ公開（v3のスカウト用。企業アカウントの人だけが見られる）
module Visibility
  extend ActiveSupport::Concern

  LEVELS = %w[private public companies].freeze

  included do
    validates :visibility, inclusion: { in: LEVELS, message: 'は本人だけ・全体に公開・企業にだけ公開のどれかにしてください' }
  end

  class_methods do
    # 見る人ごとに、見てよいものだけに絞る
    def visible_to(user)
      levels = ['public']
      levels << 'companies' if user&.company_member?
      scope = where(visibility: levels)
      user ? scope.or(where(user_id: user.id)) : scope
    end
  end

  def visible_to?(user)
    return true if visibility == 'public'
    return false unless user
    return true if user_id.present? && user_id == user.id

    visibility == 'companies' && user.company_member?
  end
end

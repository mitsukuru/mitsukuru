# 閲覧の記録（誰がどの実績を見たか）。v3で、企業がどの開発者の実績を見たかを本人に伝えるために使う。
# 個人どうしの閲覧は記録しない。
class ContentView < ApplicationRecord
  belongs_to :viewer, class_name: 'User', optional: true
  belongs_to :organization, optional: true
  belongs_to :viewable, polymorphic: true

  # 企業の人が、他人の実績を見たときだけ記録する
  def self.record(viewable:, viewer:)
    return nil unless viewer&.company_member?
    return nil if viewable.respond_to?(:user_id) && viewable.user_id == viewer.id

    create!(viewable: viewable, viewer: viewer, organization: viewer.organizations.first)
  end
end

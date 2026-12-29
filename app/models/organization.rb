# 企業（v3でスカウトを送る側）。複数人で使う前提のため、人とは所属でつなぐ
class Organization < ApplicationRecord
  has_many :organization_memberships, dependent: :destroy
  has_many :users, through: :organization_memberships
  has_many :content_views, dependent: :nullify

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true,
                   format: { with: /\A[a-z0-9][a-z0-9-]*\z/, message: 'は半角の英小文字・数字・ハイフンにしてください' }
end

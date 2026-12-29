class OrganizationMembership < ApplicationRecord
  ROLES = %w[owner member].freeze

  belongs_to :organization
  belongs_to :user

  validates :role, inclusion: { in: ROLES }
  validates :user_id, uniqueness: { scope: :organization_id }
end

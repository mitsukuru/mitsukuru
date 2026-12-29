class User < ApplicationRecord
  # OAuth authentication with Sorcery
  authenticates_with_sorcery!
  
  # Associations
  has_many :posts, dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :reactions, dependent: :destroy
  has_many :authentications, dependent: :destroy
  has_many :notifications, dependent: :destroy
  has_many :login_codes, dependent: :delete_all
  has_many :diagnoses, dependent: :nullify
  has_many :consultations, dependent: :destroy
  has_many :consultation_answers, dependent: :destroy
  has_many :organization_memberships, dependent: :destroy
  has_many :organizations, through: :organization_memberships
  has_many :content_views, foreign_key: :viewer_id, dependent: :nullify, inverse_of: :viewer
  accepts_nested_attributes_for :authentications
  
  # 未読通知数を取得
  def unread_notifications_count
    notifications.unread.count
  end
  
  # アカウント種別。企業（company）は組織に所属して使う（v3のスカウト用）
  ACCOUNT_TYPES = %w[individual company].freeze

  # Validations
  validates :email, presence: true, uniqueness: { case_sensitive: false }
  validates :name, presence: true
  validates :account_type, inclusion: { in: ACCOUNT_TYPES }

  # 企業にだけ公開された実績を見られる人
  def company_member?
    account_type == 'company' && organization_memberships.exists?
  end
  
  # Callbacks
  before_save :downcase_email
  before_create :generate_api_token
  
  # JSONに出してはいけない項目。render json: user などで誤って漏れないよう、
  # シリアライズ時に必ず除外する。
  SENSITIVE_ATTRIBUTES = %w[api_token crypted_password salt].freeze

  def serializable_hash(options = nil)
    options = (options || {}).dup
    options[:except] = Array(options[:except]).map(&:to_s) | SENSITIVE_ATTRIBUTES
    super(options)
  end

  # 誰にでも見せてよいプロフィール項目
  def public_profile
    { id: id, name: name, remote_avatar_url: remote_avatar_url }
  end

  # API Token methods
  def regenerate_api_token!
    self.api_token = generate_token
    save!
  end
  
  def self.find_by_api_token(token)
    find_by(api_token: token) if token.present?
  end
  
  private
  
  def downcase_email
    self.email = email.downcase if email.present?
  end
  
  def generate_api_token
    self.api_token = generate_token
  end
  
  def generate_token
    loop do
      token = SecureRandom.urlsafe_base64(32)
      break token unless User.exists?(api_token: token)
    end
  end
end

class Post < ApplicationRecord
  include Visibility

  has_many :content_views, as: :viewable, dependent: :delete_all

  # プロダクトの種類。診断で使う公開データの取り方が種類ごとに変わる。
  PRODUCT_TYPES = %w[ios_app web_service other].freeze
  # 例: https://apps.apple.com/jp/app/some-app/id123456789
  APP_STORE_URL_PATTERN = %r{\Ahttps://apps\.apple\.com/(?:[a-z]{2}/)?app/(?:[^/?#]+/)?id(\d+)(?:[/?#].*)?\z}i
  # 画面でリンクとして表示するため、GitHubのリポジトリURLだけを受け付ける。
  # javascript: などのURLを保存できると、リンクを押した人のブラウザで任意のスクリプトが動いてしまう。
  REPOSITORY_URL_PATTERN = %r{\Ahttps://github\.com/[A-Za-z0-9-]+/[A-Za-z0-9._-]+/?\z}

  belongs_to :user
  has_many :comments, dependent: :destroy
  has_many :reactions, dependent: :destroy
  has_many :post_tags, dependent: :destroy
  has_many :tags, through: :post_tags
  has_many :diagnoses, dependent: :nullify
  has_many :product_metrics, dependent: :delete_all
  has_many :consultations, dependent: :nullify
  mount_uploader :image_url, PostImageUploader

  # 追加画像のJSONシリアライズ
  serialize :additional_images, JSON

  before_validation :normalize_product_urls
  before_validation { self.repository_url = repository_url.to_s.strip.presence }

  validates :product_type, inclusion: { in: PRODUCT_TYPES, message: 'が正しくありません' }
  validates :app_store_url, presence: { message: 'を入力してください' }, if: :ios_app?
  validates :web_url, presence: { message: 'を入力してください' }, if: :web_service?
  validates :app_store_url, format: { with: APP_STORE_URL_PATTERN, message: 'はApp StoreのアプリURL（https://apps.apple.com/…/id数字）を入力してください' },
                            allow_blank: true
  validate :web_url_must_be_http
  validates :repository_url,
            format: { with: REPOSITORY_URL_PATTERN, message: 'は https://github.com/ユーザー名/リポジトリ名 の形にしてください' },
            allow_nil: true

  HUMAN_ATTRIBUTE_NAMES = {
    'product_type' => 'プロダクトの種類',
    'app_store_url' => 'App StoreのURL',
    'web_url' => 'WebサービスのURL',
    'repository_url' => 'GitHubのリポジトリURL'
  }.freeze

  # エラーメッセージを日本語の項目名で出す
  def self.human_attribute_name(attr, options = {})
    HUMAN_ATTRIBUTE_NAMES[attr.to_s] || super
  end

  def ios_app?
    product_type == 'ios_app'
  end

  def web_service?
    product_type == 'web_service'
  end

  # 診断に使う対象。iOSアプリならApp StoreのアプリID、WebサービスならURL。
  def diagnosis_target
    if ios_app? && app_store_id.present?
      { kind: 'ios_app', app_store_id: app_store_id, url: app_store_url }
    elsif web_service? && web_url.present?
      { kind: 'web_service', url: web_url }
    end
  end

  # 全ての画像を取得するメソッド
  def all_images
    images = []
    images << image_url if image_url.present?

    # additional_imagesから画像を追加
    if additional_images.present? && additional_images.is_a?(Array)
      additional_images.each do |img_path|
        images << { url: img_path } if img_path.present?
      end
    end

    images
  end

  def comments_count
    comments.count
  end

  # リアクション統計を高速取得
  def reactions_stats
    Reaction.stats_for_post(id)
  end

  # 特定ユーザーのリアクション状態を取得
  def user_reactions(user_id)
    return {} unless user_id
    Reaction.user_reactions_for_post(id, user_id)
  end

  private

  def normalize_product_urls
    self.product_type = product_type.presence || 'other'
    self.app_store_url = app_store_url.to_s.strip.presence
    self.web_url = web_url.to_s.strip.presence
    self.app_store_id = app_store_url && app_store_url[APP_STORE_URL_PATTERN, 1]
  end

  def web_url_must_be_http
    return if web_url.blank?

    uri = URI.parse(web_url)
    unless uri.is_a?(URI::HTTP) && uri.host.present?
      errors.add(:web_url, 'はhttp://またはhttps://で始まるURLを入力してください')
    end
  rescue URI::InvalidURIError
    errors.add(:web_url, 'の形式が正しくありません')
  end
end

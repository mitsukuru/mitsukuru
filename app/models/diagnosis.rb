# プロダクトの公開データをもとにしたAI診断の1回分
class Diagnosis < ApplicationRecord
  include Visibility

  KINDS = %w[ios_app web_service].freeze
  STATUSES = %w[pending running succeeded failed].freeze

  # 同じ対象への診断依頼は、この期間内なら前回の結果を返す（AIの費用と外部への負荷を抑える）
  REUSE_WINDOW = 24.hours

  belongs_to :post, optional: true
  belongs_to :user, optional: true
  has_many :consultations, dependent: :nullify

  serialize :signals, JSON
  serialize :result, JSON

  validates :token, presence: true, uniqueness: true
  validates :target_kind, inclusion: { in: KINDS }
  validates :target_key, :target_url, presence: true
  validates :status, inclusion: { in: STATUSES }

  before_validation :assign_token, on: :create

  scope :succeeded, -> { where(status: 'succeeded') }
  scope :for_target, ->(kind, key) { where(target_kind: kind, target_key: key) }

  def finished?
    %w[succeeded failed].include?(status)
  end

  # 使い回せる最新の診断
  def self.reusable_for(kind:, key:)
    succeeded.for_target(kind, key).where('completed_at >= ?', REUSE_WINDOW.ago).order(completed_at: :desc).first
  end

  # 進行中の診断（同じ対象への重複実行を防ぐ）
  def self.in_progress_for(kind:, key:)
    for_target(kind, key).where(status: %w[pending running]).where('created_at >= ?', 10.minutes.ago)
                         .order(created_at: :desc).first
  end

  # 公開設定で選べる値（企業にだけ公開は v3 で使う）
  SHAREABLE_VISIBILITIES = %w[private public].freeze

  # 診断結果を見られるか。
  #   public  … 誰でも
  #   private … 本人だけ。未ログインで作った診断（持ち主なし）は、URLを知っている人を本人とみなす
  def viewable_by?(viewer)
    return true if visibility == 'public'
    return true if user_id.nil?

    viewer.present? && viewer.id == user_id
  end

  # 公開設定を変えられるか。持ち主なしの診断は、ログインした人が自分のものとして引き取れる
  def editable_by?(viewer)
    viewer.present? && (user_id.nil? || user_id == viewer.id)
  end

  # 終わった診断を、別の人のための診断として複製する。
  # 同じURLの結果を使い回すときに、他人の非公開の診断をそのまま見せないため。
  def copy_for(owner)
    Diagnosis.create!(
      user: owner, target_kind: target_kind, target_key: target_key, target_url: target_url,
      status: status, error_message: error_message, snapshot_key: snapshot_key, genre: genre,
      signals: signals, result: result, ai_model: ai_model, ai_used: ai_used, completed_at: completed_at
    )
  end

  # 画面に返す形。収集した生データ（signals）のうち、表示に要る部分だけを返す。
  def as_api_json(viewer: nil)
    {
      token: token,
      status: status,
      visibility: visibility,
      editable: editable_by?(viewer),
      target_kind: target_kind,
      target_url: target_url,
      post_id: post_id,
      error_message: error_message,
      ai_used: ai_used,
      completed_at: completed_at,
      created_at: created_at,
      result: status == 'succeeded' ? result_with_current_benchmark : nil
    }
  end

  # 比較は、診断した時点で比べる相手が少ないと空になる（先に診断したアプリほど空になりやすい）。
  # 表示のたびに、今ある比較データで計算し直す。保存してある結果そのものは変えない。
  def result_with_current_benchmark
    return result unless target_kind == 'ios_app' && result.is_a?(Hash) && result['metrics'].is_a?(Hash)

    benchmark = Diagnostics::Benchmark.new(kind: target_kind, genre: genre, target_key: target_key,
                                           metrics: result['metrics']).call
    result.merge('benchmark' => benchmark)
  end

  private

  def assign_token
    self.token ||= SecureRandom.urlsafe_base64(16)
  end
end

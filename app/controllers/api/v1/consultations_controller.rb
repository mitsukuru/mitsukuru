# ホーム画面の「相談」タブ。回答待ち → 回答あり → 解決済み の順に返す。
# 相談の作成・回答・「解決した」は、相談ページを作るときに足す。
class Api::V1::ConsultationsController < ApplicationController
  include CardUrls

  LIMIT = 30

  before_action :require_login

  # GET /api/v1/consultations
  def index
    consultations = Consultation.for_feed.includes(:user).limit(LIMIT)
    render json: {
      status: 200,
      waiting_count: Consultation.waiting.count,
      consultations: consultations.map { |c| consultation_json(c) }
    }
  end

  private

  def consultation_json(consultation)
    context = consultation.context.is_a?(Hash) ? consultation.context : {}
    {
      id: consultation.id,
      title: consultation.title,
      status: consultation.status,
      answers_count: consultation.answers_count,
      created_at: consultation.created_at,
      solved_at: consultation.solved_at,
      user: { id: consultation.user.id, name: consultation.user.name, remote_avatar_url: consultation.user.remote_avatar_url },
      context: {
        app_name: context['app_name'],
        icon_url: apple_image_url(context['icon_url']),
        headline: context['headline'],
        comparison: comparison_json(context['comparison'])
      }
    }
  end

  def comparison_json(comparison)
    return nil unless comparison.is_a?(Hash) && comparison['mine'].is_a?(Numeric) && comparison['median'].is_a?(Numeric)

    comparison.slice('key', 'unit', 'mine', 'median', 'higher_is_better', 'peer_count', 'scope', 'genre')
  end
end

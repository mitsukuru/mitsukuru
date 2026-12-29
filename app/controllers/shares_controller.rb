# SNSで共有されたときのプレビュー（OGP）用のページ。
# 画面はフロントエンド（別サーバー）で動くため、SNSのクローラーが読めるHTMLをここで返し、
# 人はすぐに結果ページへ移る。公開された診断だけを扱う。
class SharesController < ApplicationController
  def diagnosis
    @diagnosis = Diagnosis.find_by(token: params[:token].to_s)
    return head :not_found unless @diagnosis && @diagnosis.visibility == 'public' && @diagnosis.status == 'succeeded'

    result = @diagnosis.result_with_current_benchmark || {}
    @name = result.dig('subject', 'name').presence || @diagnosis.target_url
    scores = Array(result['scores']).map { |s| "#{s['label']}#{s['score']}点" }.join('・')
    @title = "#{@name}のAI診断結果｜Mitsukuru"
    @description = [scores.presence, result['summary']].compact.join('。').truncate(200)
    @result_url = frontend_url("/diagnosis/#{@diagnosis.token}")
    @share_url = "#{request.base_url}/share/diagnoses/#{@diagnosis.token}"
    @image_url = "#{request.base_url}/ogp/diagnosis.png"

    render :diagnosis, layout: false
  end
end

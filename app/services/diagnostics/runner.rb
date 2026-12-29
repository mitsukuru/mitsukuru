module Diagnostics
  # 診断を1回実行する：公開データを集める → ルールで所見を出す → （使えれば）AIが提案をまとめる → 保存
  class Runner
    # 所見が前回と同じなら、前回のAIの提案を使い回してAIの費用を抑える
    ADVICE_REUSE_WINDOW = 7.days

    USER_FACING_ERRORS = [
      Http::FetchError, IosCollector::NotFound, IosCollector::InvalidAppId, WebCollector::PageError, Target::InvalidUrl
    ].freeze

    def initialize(diagnosis, http: Http.new, advisor: AiAdvisor.new, use_ai: true)
      @diagnosis = diagnosis
      @http = http
      @advisor = advisor
      @use_ai = use_ai
    end

    def call
      @diagnosis.update!(status: 'running')

      collector = build_collector
      signals = collector.call
      findings = Findings.new(signals).call
      review_topics = @diagnosis.target_kind == 'ios_app' ? Findings.review_topics(signals.dig('reviews', 'low_rating_samples')) : []
      metrics = metrics_for(signals)
      genre = signals.dig('app', 'genre')
      benchmark = Diagnostics::Benchmark.new(kind: @diagnosis.target_kind, genre: genre, target_key: @diagnosis.target_key, metrics: metrics).call
      # 同じジャンル（・規模）と比べて劣っている点も、改善の候補に入れる
      findings = Findings.sort(findings + Findings.from_benchmark(benchmark, findings.map { |f| f['id'] }))

      advice, ai_model = advice_for(signals, findings, review_topics, benchmark)

      @diagnosis.update!(
        status: 'succeeded',
        signals: signals,
        snapshot_key: collector.snapshot_key_for(signals),
        genre: genre,
        ai_used: advice.present?,
        ai_model: ai_model,
        completed_at: Time.current,
        result: {
          'subject' => subject_for(signals),
          'summary' => advice&.dig('summary') || Scoring.rule_summary(findings),
          'scores' => Scoring.category_scores(findings),
          'category_comments' => advice&.dig('category_comments') || {},
          'top_improvements' => advice&.dig('top_improvements') || Scoring.rule_top_improvements(findings),
          'findings' => findings,
          'review_topics' => review_topics,
          'metrics' => metrics,
          'benchmark' => benchmark,
          'data_notes' => data_notes(signals)
        }
      )
      @diagnosis
    rescue *USER_FACING_ERRORS => e
      fail_with(e.message)
    rescue StandardError => e
      Rails.logger.error "診断に失敗しました（diagnosis=#{@diagnosis.id}）: #{e.class}: #{e.message}"
      fail_with('診断中にエラーが発生しました。時間をおいてもう一度お試しください。')
    end

    private

    def build_collector
      case @diagnosis.target_kind
      when 'ios_app' then IosCollector.new(@diagnosis.target_key, http: @http)
      when 'web_service' then WebCollector.new(@diagnosis.target_url, http: @http)
      else raise Target::InvalidUrl, '対応していない種類です'
      end
    end

    def advice_for(signals, findings, review_topics, benchmark)
      return [nil, nil] unless @use_ai

      previous = reusable_advice(findings)
      return [previous['advice'], previous['ai_model']] if previous

      advice = @advisor.advise(signals: signals, findings: findings, review_topics: review_topics, benchmark: benchmark)
      [advice, advice ? AiAdvisor.model : nil]
    end

    def reusable_advice(findings)
      ids = findings.map { |f| f['id'] }.sort
      previous = Diagnosis.succeeded.where(ai_used: true)
                          .for_target(@diagnosis.target_kind, @diagnosis.target_key)
                          .where('completed_at >= ?', ADVICE_REUSE_WINDOW.ago)
                          .where.not(id: @diagnosis.id)
                          .order(completed_at: :desc).first
      return nil unless previous && previous.result.is_a?(Hash)
      return nil unless Array(previous.result['findings']).map { |f| f['id'] }.sort == ids

      {
        'advice' => previous.result.slice('summary', 'top_improvements', 'category_comments'),
        'ai_model' => previous.ai_model
      }
    end

    def metrics_for(signals)
      case signals['kind']
      when 'ios_app'
        app = signals['app'] || {}
        released = Time.zone.parse(app['current_version_release_date'].to_s)
        {
          'screenshot_count' => app['screenshot_count'],
          'rating_count' => app['rating_count'],
          'rating' => app['rating'],
          'days_since_update' => released ? ((Time.current - released) / 1.day).floor : nil,
          'description_length' => app['description'].to_s.length
        }
      when 'web_service'
        page = signals['page'] || {}
        tech = signals['technical'] || {}
        {
          'response_ms' => tech['response_ms'],
          'html_kb' => tech['html_kb'],
          'cta_count' => Array(page['cta_texts']).size,
          'image_count' => page['image_count']
        }
      else
        {}
      end
    end

    def subject_for(signals)
      if signals['kind'] == 'ios_app'
        app = signals['app'] || {}
        { 'name' => app['name'], 'genre' => app['genre'], 'seller' => app['seller'], 'version' => app['version'],
          'url' => app['track_view_url'] || @diagnosis.target_url }
      else
        { 'name' => signals.dig('page', 'title').presence || @diagnosis.target_url, 'url' => @diagnosis.target_url }
      end
    end

    def data_notes(signals)
      if @diagnosis.target_kind == 'ios_app'
        notes = ['日本のApp Storeの公開データをもとにしています。',
                 'レビューは直近のものだけを取得しているため、全体の傾向とずれることがあります。']
        errors = Array(signals.dig('reviews', 'fetch_errors'))
        notes << "レビューの一部を取得できませんでした（#{errors.first}）。ユーザーの声の評価は参考程度に見てください。" if errors.any?
        notes
      else
        ['公開されているページ（1ページ分）の内容と応答ヘッダーをもとにしています。',
         '応答時間は診断時に1回だけ計測した値です。']
      end
    end

    def fail_with(message)
      @diagnosis.update!(status: 'failed', error_message: message, completed_at: Time.current)
      @diagnosis
    end
  end
end

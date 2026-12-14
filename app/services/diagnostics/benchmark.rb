module Diagnostics
  # 同じジャンル（できれば同じ規模）のアプリと比べる。
  # 比べる相手は、これまでに診断した公開データ。数が足りないうちは比較を出さない。
  class Benchmark
    MIN_PEERS = 5
    LOOKBACK = 180.days
    IOS_METRICS = {
      'screenshot_count' => { label: 'スクリーンショット枚数', unit: '枚', higher_is_better: true },
      'rating_count' => { label: '評価の数', unit: '件', higher_is_better: true },
      'days_since_update' => { label: '最終更新からの日数', unit: '日', higher_is_better: false },
      'description_length' => { label: '説明文の文字数', unit: '文字', higher_is_better: true }
    }.freeze

    # 評価の数で規模を分ける
    def self.scale_band(rating_count)
      count = rating_count.to_i
      if count < 100 then 'small'
      elsif count < 1000 then 'medium'
      else 'large'
      end
    end

    def initialize(kind:, genre:, target_key:, metrics:)
      @kind = kind
      @genre = genre
      @target_key = target_key
      @metrics = metrics || {}
    end

    def call
      return unavailable('Webサービスの比較は準備中です') unless @kind == 'ios_app'
      return unavailable('ジャンルがわからないため比較できません') if @genre.blank?

      peers = peer_metrics
      band = self.class.scale_band(@metrics['rating_count'])
      same_scale = peers.select { |m| self.class.scale_band(m['rating_count']) == band }

      scope, pool =
        if same_scale.size >= MIN_PEERS
          ['same_genre_and_scale', same_scale]
        else
          ['same_genre', peers]
        end

      if pool.size < MIN_PEERS
        return unavailable("同じジャンル（#{@genre}）の比較データを集めています（現在#{pool.size}件）", peer_count: pool.size)
      end

      items = IOS_METRICS.filter_map do |key, meta|
        values = pool.filter_map { |m| m[key] }.map(&:to_f)
        next if values.size < MIN_PEERS || @metrics[key].nil?

        {
          'key' => key, 'label' => meta[:label], 'unit' => meta[:unit],
          'mine' => @metrics[key], 'median' => median(values).round(1),
          'higher_is_better' => meta[:higher_is_better], 'peer_count' => values.size
        }
      end

      { 'available' => true, 'genre' => @genre, 'scope' => scope, 'peer_count' => pool.size, 'items' => items }
    end

    private

    def peer_metrics
      Diagnosis.succeeded
               .where(target_kind: 'ios_app', genre: @genre)
               .where.not(target_key: @target_key)
               .where('completed_at >= ?', LOOKBACK.ago)
               .order(completed_at: :desc)
               .limit(500)
               .to_a
               .uniq(&:target_key)
               .filter_map { |d| d.result.is_a?(Hash) ? d.result['metrics'] : nil }
    end

    def median(values)
      sorted = values.sort
      mid = sorted.size / 2
      sorted.size.odd? ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2.0
    end

    def unavailable(message, peer_count: 0)
      { 'available' => false, 'message' => message, 'peer_count' => peer_count, 'items' => [] }
    end
  end
end

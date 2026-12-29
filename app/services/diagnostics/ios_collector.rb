module Diagnostics
  # App Storeの公開データ（アプリ情報とレビュー）を集める。
  # - アプリ情報：iTunes Lookup API
  # - レビュー：カスタマーレビューのRSS（JSON）。直近のレビューが中心で、取れる件数には限りがある
  class IosCollector
    class NotFound < StandardError; end
    class InvalidAppId < StandardError; end

    LOOKUP_URL = 'https://itunes.apple.com/lookup'.freeze
    # robots.txt で国コード付きのパス（/jp/rss/...）が除外されているため、?cc= で国を指定する
    REVIEWS_URL = 'https://itunes.apple.com/rss/customerreviews/page=%<page>d/id=%<id>s/sortby=mostrecent/json'.freeze
    REVIEW_PAGES = 2
    MAX_TEXT = 400

    def initialize(app_id, country: 'jp', http: Http.new)
      @app_id = app_id.to_s
      raise InvalidAppId, 'App StoreのアプリIDが正しくありません' unless @app_id.match?(/\A\d+\z/)

      @country = country
      @http = http
    end

    def call
      app = fetch_app
      reviews = fetch_reviews

      {
        'kind' => 'ios_app',
        'fetched_at' => Time.current.iso8601,
        'app' => app,
        'reviews' => summarize_reviews(reviews)
      }
    end

    def snapshot_key_for(signals)
      app = signals['app'] || {}
      "#{app['version']}@#{app['current_version_release_date']}"
    end

    private

    def fetch_app
      json = @http.get_json("#{LOOKUP_URL}?#{URI.encode_www_form(id: @app_id, country: @country)}")
      result = Array(json['results']).first
      raise NotFound, 'App Storeでアプリが見つかりません（日本のストアで公開されているか確認してください）' unless result

      {
        'name' => result['trackName'],
        'seller' => result['sellerName'],
        'genre' => result['primaryGenreName'],
        'price' => result['price'],
        'formatted_price' => result['formattedPrice'],
        'rating' => result['averageUserRating'],
        'rating_count' => result['userRatingCount'].to_i,
        'rating_current_version' => result['averageUserRatingForCurrentVersion'],
        'rating_count_current_version' => result['userRatingCountForCurrentVersion'].to_i,
        'version' => result['version'],
        'current_version_release_date' => result['currentVersionReleaseDate'],
        'release_date' => result['releaseDate'],
        'release_notes' => result['releaseNotes'].to_s.truncate(1000),
        'description' => result['description'].to_s.truncate(4000),
        'screenshot_count' => Array(result['screenshotUrls']).size,
        # ホームのカードに出すアイコンと画面画像（App Storeの公開画像）
        'icon_url' => result['artworkUrl512'] || result['artworkUrl100'],
        'screenshot_urls' => Array(result['screenshotUrls']).first(3),
        'ipad_screenshot_count' => Array(result['ipadScreenshotUrls']).size,
        'languages' => Array(result['languageCodesISO2A']),
        'file_size_mb' => (result['fileSizeBytes'].to_f / 1_048_576).round(1),
        'minimum_os_version' => result['minimumOsVersion'],
        'track_view_url' => result['trackViewUrl']
      }
    end

    def fetch_reviews
      reviews = []
      @review_errors = []
      REVIEW_PAGES.times do |i|
        url = format(REVIEWS_URL, page: i + 1, id: @app_id) + "?#{URI.encode_www_form(cc: @country)}"
        entries = begin
          Array.wrap(@http.get_json(url).dig('feed', 'entry'))
        rescue Http::FetchError => e
          # レビューが取れなくても、アプリ情報だけで診断を続ける。ただし理由は結果に残す
          @review_errors << "#{i + 1}ページ目: #{e.message}"
          []
        end
        page_reviews = entries.filter_map { |entry| parse_review(entry) }
        break if page_reviews.empty?

        reviews.concat(page_reviews)
      end
      reviews
    end

    def parse_review(entry)
      rating = entry.dig('im:rating', 'label')
      return nil if rating.blank? # 先頭にアプリ自体の情報が入ることがある

      {
        'rating' => rating.to_i,
        'title' => entry.dig('title', 'label').to_s.truncate(120),
        'content' => entry.dig('content', 'label').to_s.squish.truncate(MAX_TEXT),
        'version' => entry.dig('im:version', 'label'),
        'updated' => entry.dig('updated', 'label')
      }
    end

    def summarize_reviews(reviews)
      low = reviews.select { |r| r['rating'] <= 2 }
      {
        'fetched_count' => reviews.size,
        'low_rating_count' => low.size,
        'average_of_fetched' => reviews.any? ? (reviews.sum { |r| r['rating'] }.to_f / reviews.size).round(2) : nil,
        'recent' => reviews.first(30),
        'low_rating_samples' => low.first(20),
        'fetch_errors' => Array(@review_errors)
      }
    end
  end
end

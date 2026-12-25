require 'nokogiri'

module Diagnostics
  # Webサービスの公開ページ（HTMLと応答ヘッダー）から、売り方と技術の手がかりを集める
  class WebCollector
    class PageError < StandardError; end

    CTA_PATTERN = /無料|登録|はじめ|始め|試す|試して|ダウンロード|申し込|今すぐ|sign\s?up|get started|start|try|download|register|join/i
    PRICING_PATTERN = /料金|価格|プラン|円|¥|￥|\$|pricing|price|plan|free/i
    SECURITY_HEADERS = {
      'strict-transport-security' => 'Strict-Transport-Security',
      'content-security-policy' => 'Content-Security-Policy',
      'x-content-type-options' => 'X-Content-Type-Options',
      'referrer-policy' => 'Referrer-Policy'
    }.freeze

    def initialize(url, http: Http.new)
      @url = url
      @http = http
    end

    def call
      response = @http.get_web_page(@url)
      raise PageError, "ページを取得できませんでした（HTTP #{response.status}）" unless (200..299).cover?(response.status)

      content_type = response.headers['content-type'].to_s
      unless content_type.blank? || content_type.include?('html')
        raise PageError, 'HTMLのページではありません'
      end

      {
        'kind' => 'web_service',
        'fetched_at' => Time.current.iso8601,
        'page' => analyze_html(response.body),
        'technical' => analyze_technical(response)
      }
    end

    def snapshot_key_for(_signals)
      Date.current.iso8601
    end

    private

    def analyze_html(html)
      doc = Nokogiri::HTML(html)
      doc.css('script, style, noscript').each(&:remove) # 本文の解析に使わない

      images = doc.css('img')
      cta_texts = (doc.css('a, button').map { |el| el.text.squish } + doc.css('input[type=submit]').map { |el| el['value'].to_s })
                  .select { |t| t.present? && t.length <= 40 && t.match?(CTA_PATTERN) }.uniq
      text = doc.at('body')&.text.to_s.squish

      {
        'title' => doc.at('title')&.text.to_s.squish,
        'meta_description' => meta(doc, 'description'),
        'og_title' => meta(doc, 'og:title', attr: 'property'),
        'og_image' => meta(doc, 'og:image', attr: 'property'),
        'h1' => doc.css('h1').map { |h| h.text.squish }.reject(&:blank?).first(5),
        'h2' => doc.css('h2').map { |h| h.text.squish }.reject(&:blank?).first(10),
        'lang' => doc.at('html')&.[]('lang'),
        'has_viewport' => doc.at('meta[name="viewport"]').present?,
        'image_count' => images.size,
        'images_missing_alt' => images.count { |img| img['alt'].nil? },
        'cta_texts' => cta_texts.first(10),
        'has_pricing_mention' => text.match?(PRICING_PATTERN),
        'form_count' => doc.css('form').size,
        'text_excerpt' => text.truncate(1500)
      }
    end

    def analyze_technical(response)
      headers = response.headers.transform_keys(&:downcase)
      # http:// で入力されても https:// へ転送されていれば HTTPS 配信とみなす
      https = URI.parse(response.final_url.presence || @url).scheme == 'https'
      present = SECURITY_HEADERS.keys.select { |h| headers[h].present? }
      frame_protected = headers['x-frame-options'].present? || headers['content-security-policy'].to_s.include?('frame-ancestors')

      {
        'https' => https,
        'final_url' => response.final_url.presence || @url,
        'status' => response.status,
        'response_ms' => response.elapsed_ms,
        'html_kb' => (response.body.bytesize / 1024.0).round(1),
        'security_headers_present' => present.map { |h| SECURITY_HEADERS[h] },
        'security_headers_missing' => (SECURITY_HEADERS.keys - present).reject { |h| h == 'strict-transport-security' && !https }
                                                                       .map { |h| SECURITY_HEADERS[h] },
        'frame_protected' => frame_protected
      }
    end

    def meta(doc, name, attr: 'name')
      doc.at("meta[#{attr}=\"#{name}\"]")&.[]('content').to_s.squish.presence
    end
  end
end

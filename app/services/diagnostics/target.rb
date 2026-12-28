module Diagnostics
  # 診断の対象。ユーザーが貼ったURL、または投稿から決める。
  class Target
    class InvalidUrl < StandardError; end

    attr_reader :kind, :key, :url

    def initialize(kind:, key:, url:)
      @kind = kind
      @key = key
      @url = url
    end

    def ios_app?
      kind == 'ios_app'
    end

    def web_service?
      kind == 'web_service'
    end

    # App StoreのアプリURLならiOSアプリ、それ以外のhttp(s)のURLならWebサービスとして扱う
    def self.from_url(raw)
      url = raw.to_s.strip
      raise InvalidUrl, 'URLを入力してください' if url.blank?
      raise InvalidUrl, 'URLが長すぎます' if url.length > 2048

      if (app_id = url[Post::APP_STORE_URL_PATTERN, 1])
        return new(kind: 'ios_app', key: app_id, url: url)
      end

      uri = URI.parse(url)
      unless uri.is_a?(URI::HTTP) && uri.host.present?
        raise InvalidUrl, 'http://またはhttps://で始まるURLを入力してください'
      end
      raise InvalidUrl, 'ユーザー名やパスワードを含むURLは使えません' if uri.userinfo.present?

      new(kind: 'web_service', key: normalize_web_url(uri), url: url)
    rescue URI::InvalidURIError
      raise InvalidUrl, 'URLの形式が正しくありません'
    end

    def self.from_post(post)
      target = post.diagnosis_target
      return nil unless target

      if target[:kind] == 'ios_app'
        new(kind: 'ios_app', key: target[:app_store_id], url: target[:url])
      else
        from_url(target[:url])
      end
    end

    # 同じページを同じ対象とみなすための正規化（ホストは小文字、末尾のスラッシュとフラグメントは無視）
    def self.normalize_web_url(uri)
      normalized = uri.dup
      normalized.scheme = normalized.scheme.downcase
      normalized.host = normalized.host.downcase
      normalized.fragment = nil
      normalized.path = '/' if normalized.path.blank?
      normalized.to_s.sub(%r{(?<=.)/\z}, '')
    end
  end
end

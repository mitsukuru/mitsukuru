# カードに出す画像のURLを整える
module CardUrls
  extend ActiveSupport::Concern

  # App Storeの画像（mzstatic.com）だけを通す。診断で集めたURLをそのまま画面に出さないため。
  APPLE_IMAGE_HOST = /(\A|\.)mzstatic\.com\z/

  private

  def apple_image_url(url)
    uri = URI.parse(url.to_s)
    uri.is_a?(URI::HTTPS) && uri.host.to_s.match?(APPLE_IMAGE_HOST) ? uri.to_s : nil
  rescue URI::InvalidURIError
    nil
  end

  # アップロードした画像は /uploads/... の相対パスなので、APIのURLを付ける
  def absolute_upload_url(path)
    path = path.to_s
    return nil if path.blank?
    return path if path.start_with?('https://', 'http://')

    path.start_with?('/') ? "#{request.base_url}#{path}" : nil
  end
end

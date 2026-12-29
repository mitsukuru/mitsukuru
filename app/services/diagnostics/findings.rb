module Diagnostics
  # 集めた公開データから、ルールで所見（気になる点）を出す。
  # どの所見にも根拠（evidence）を付ける。AIはこの所見をもとに提案するので、根拠のない提案は出さない。
  class Findings
    CATEGORIES = {
      'marketing' => '売り方',
      'technical' => '技術',
      'user_voice' => 'ユーザーの声'
    }.freeze
    SEVERITY_ORDER = { 'high' => 0, 'medium' => 1, 'low' => 2 }.freeze

    # 低評価レビューでよく出る不満の分類（キーワードで数える）
    # 英単語は \b で区切り、bad や flag のような別の単語の一部に反応しないようにする
    # （実際のApp Storeの低評価レビューで分類から漏れた言い回しを足している）
    REVIEW_TOPICS = {
      'crash' => { label: 'クラッシュ・動かない', category: 'technical', pattern: /落ち|クラッシュ|強制終了|起動しな|開かな|動かな|フリーズ|\bcrash|\bfreez/i },
      'slow' => { label: '重い・遅い', category: 'technical', pattern: /重い|遅い|もっさり|読み込み|ロードが|\bslow|\blag(gy|s)?\b/i },
      'login' => { label: 'ログイン・アカウント', category: 'technical', pattern: /ログイン|サインイン|アカウント|認証|\blog ?in\b|\bsign ?in\b/i },
      'pricing' => { label: '課金・価格', category: 'marketing', pattern: /課金|高い|有料|サブスク|値段|料金|返金|\bsubscriptions?\b|\bprice|\bexpensive/i },
      'ads' => { label: '広告', category: 'marketing', pattern: /広告|宣伝|\bCM\b|\bads?\b|\badvert/i },
      'usability' => { label: '使いにくい・わかりにくい', category: 'user_voice',
                       pattern: /わかりにく|分かりにく|使いにく|使いづら|見にく|見づら|不便|操作が|わからな|分からな|わかりません|分かりません|\bconfusing|hard to use/i },
      'bug' => { label: '不具合・バグ', category: 'technical', pattern: /バグ|不具合|エラー|表示されな|消え|勝手に|合わな|おかしい|\bbugs?\b|\berrors?\b/i },
      'update' => { label: 'アップデート後の変化', category: 'user_voice', pattern: /アップデート|アプデ|前のに戻|元に戻|前の方が|以前は|戻して|\bupdate/i },
      'request' => { label: '機能の要望', category: 'user_voice', pattern: /ほしい|欲しい|希望|要望|追加して|対応して|足りな|\bplease add|\bwish\b/i }
    }.freeze

    def initialize(signals, now: Time.current)
      @signals = signals
      @now = now
    end

    def call
      list =
        case @signals['kind']
        when 'ios_app' then ios_findings
        when 'web_service' then web_findings
        else []
        end
      self.class.sort(list)
    end

    # 低評価レビューの不満を分類して数える（AIへの材料と画面表示に使う）
    def self.sort(list)
      list.sort_by { |f| [SEVERITY_ORDER.fetch(f['severity']), f['id']] }
    end

    # 同じジャンル（・規模）の中央値と比べて、はっきり劣っている項目を所見にする。
    # 同じ観点の所見がすでにあるとき（例：スクリーンショットが3枚未満）は重ねない。
    def self.from_benchmark(benchmark, existing_ids)
      return [] unless benchmark.is_a?(Hash) && benchmark['available']

      items = Array(benchmark['items']).index_by { |i| i['key'] }
      scope = benchmark['scope'] == 'same_genre_and_scale' ? '同じジャンル・同じ規模' : '同じジャンル'
      peers = "#{scope}のアプリ#{benchmark['peer_count']}件"
      build = lambda do |id, category, severity, title, detail, evidence, suggestion|
        { 'id' => id, 'category' => category, 'severity' => severity, 'title' => title,
          'detail' => detail, 'evidence' => evidence, 'suggestion' => suggestion, 'source' => 'benchmark' }
      end
      list = []

      if (shots = items['screenshot_count']) && !existing_ids.include?('ios_few_screenshots') &&
         shots['median'].to_f - shots['mine'].to_f >= 2
        list << build.call('ios_screenshots_below_peers', 'marketing', 'medium',
                           "スクリーンショットが#{scope}より少ない",
                           "#{peers}と比べて、見せている画面が少なめです。",
                           "あなた: #{shots['mine']}枚／中央値: #{shots['median'].to_f.round}枚（#{peers}）",
                           "中央値の#{shots['median'].to_f.ceil}枚を目安に、主な機能と使う場面を見せる画像を足す")
      end

      if (desc = items['description_length']) && !existing_ids.include?('ios_short_description') &&
         desc['mine'].to_f < desc['median'].to_f * 0.5
        list << build.call('ios_description_below_peers', 'marketing', 'low',
                           "説明文が#{scope}より短い",
                           "#{peers}の半分以下の長さで、伝えきれていない可能性があります。",
                           "あなた: #{desc['mine']}文字／中央値: #{desc['median'].to_f.round}文字（#{peers}）",
                           '誰のどんな困りごとを解決するか、主な機能、ほかのアプリとの違いを書き足す')
      end

      if (days = items['days_since_update']) && !existing_ids.include?('ios_stale') &&
         days['mine'].to_f > [days['median'].to_f * 3, 90].max
        list << build.call('ios_update_slower_than_peers', 'technical', 'medium',
                           "更新の間隔が#{scope}より空いている",
                           "#{peers}はもっと短い間隔で更新しています。",
                           "最終更新から: #{days['mine']}日／中央値: #{days['median'].to_f.round}日（#{peers}）",
                           '小さな改善でもよいので、定期的にアップデートを出す')
      end

      if (count = items['rating_count']) && !existing_ids.include?('ios_few_ratings') &&
         count['mine'].to_f < count['median'].to_f * 0.5
        list << build.call('ios_ratings_below_peers', 'marketing', 'low',
                           "評価の数が#{scope}より少ない",
                           "#{peers}の半分以下で、ストアで信頼されにくくなります。",
                           "あなた: #{count['mine']}件／中央値: #{count['median'].to_f.round}件（#{peers}）",
                           '満足した操作の直後など、よいタイミングでアプリ内のレビュー依頼を出す')
      end

      list
    end

    def self.review_topics(reviews)
      low = Array(reviews)
      REVIEW_TOPICS.filter_map do |key, topic|
        hits = low.select { |r| "#{r['title']} #{r['content']}".match?(topic[:pattern]) }
        next if hits.empty?

        { 'key' => key, 'label' => topic[:label], 'category' => topic[:category], 'count' => hits.size,
          'examples' => hits.first(2).map { |r| r['content'].to_s.truncate(120) } }
      end.sort_by { |t| -t['count'] }
    end

    private

    def finding(id, category, severity, title, detail, evidence, suggestion)
      { 'id' => id, 'category' => category, 'severity' => severity, 'title' => title,
        'detail' => detail, 'evidence' => evidence, 'suggestion' => suggestion }
    end

    # ---- iOSアプリ ----

    def ios_findings
      app = @signals['app'] || {}
      reviews = @signals['reviews'] || {}
      list = []

      shots = app['screenshot_count'].to_i
      if shots < 3
        list << finding('ios_few_screenshots', 'marketing', shots.zero? ? 'high' : 'medium',
                        'スクリーンショットが少ない',
                        'ストアの訪問者はまずスクリーンショットで判断します。枚数が少ないと、何ができるアプリか伝わりにくくなります。',
                        "iPhone用スクリーンショット: #{shots}枚",
                        '主な使い方を3〜5枚で順番に見せ、1枚目に一番の価値を短いコピーで載せる')
      end

      desc = app['description'].to_s
      if desc.length < 200
        list << finding('ios_short_description', 'marketing', 'medium',
                        '説明文が短い',
                        '説明文が短いと、誰のどんな困りごとを解決するアプリかが伝わりません。',
                        "説明文: #{desc.length}文字",
                        '冒頭の数行に「誰の・どんな困りごとを・どう解決するか」を書き、主な機能を箇条書きにする')
      end

      if (released = parse_time(app['current_version_release_date']))
        days = ((@now - released) / 1.day).floor
        if days >= 365
          list << finding('ios_stale', 'technical', 'high', '1年以上更新されていない',
                          '長く更新がないと、最新のiOSでの動作や、開発が続いているかを不安に思われます。',
                          "最終更新: #{released.to_date}（#{days}日前）",
                          '最新のiOSで動作を確認し、小さな改善でも定期的にアップデートを出す')
        elsif days >= 180
          list << finding('ios_stale', 'technical', 'medium', '半年以上更新されていない',
                          '更新の間隔が空くと、開発が続いているかを不安に思われます。',
                          "最終更新: #{released.to_date}（#{days}日前）",
                          '改善点をまとめて次のアップデートを出し、リリースノートで変更点を伝える')
        end
      end

      count = app['rating_count'].to_i
      rating = app['rating'].to_f
      if count >= 5 && rating < 3.5
        list << finding('ios_low_rating', 'user_voice', 'high', '評価が低い',
                        '評価の平均が低いと、ストアで選ばれにくくなります。',
                        "平均評価: #{rating.round(1)}（#{count}件）",
                        '低評価レビューに多い不満から直し、改善したことをレビューへの返信やリリースノートで伝える')
      elsif count < 10
        list << finding('ios_few_ratings', 'marketing', 'low', '評価の数が少ない',
                        '評価が少ないと、ストアで信頼されにくくなります。',
                        "評価の数: #{count}件",
                        '満足した操作の直後など、よいタイミングでアプリ内のレビュー依頼を出す')
      end

      languages = Array(app['languages'])
      if languages.any? && !languages.include?('JA')
        list << finding('ios_no_japanese', 'marketing', 'medium', '日本語に対応していない',
                        '日本のストアで公開しているのに、対応言語に日本語がありません。',
                        "対応言語: #{languages.join(', ')}",
                        'ストアの説明文とアプリ内の主要な画面を日本語に対応させる')
      end

      notes = app['release_notes'].to_s.strip
      if notes.present? && notes.length < 30
        list << finding('ios_thin_release_notes', 'marketing', 'low', 'リリースノートが短い',
                        '変更点が伝わらないと、アップデートの価値が伝わりません。',
                        "最新のリリースノート: 「#{notes.truncate(30)}」",
                        '新機能や直した不具合を、ユーザーにとっての変化として書く')
      end

      fetched = reviews['fetched_count'].to_i
      low = reviews['low_rating_count'].to_i
      if fetched >= 5 && low.to_f / fetched >= 0.3
        topics = self.class.review_topics(reviews['low_rating_samples'])
        top = topics.first
        list << finding('ios_many_low_reviews', top ? top['category'] : 'user_voice', 'high',
                        '直近のレビューに低評価が多い',
                        top ? "低評価レビューでは「#{top['label']}」に関する不満が多く出ています。" : '直近のレビューで不満が目立ちます。',
                        "直近#{fetched}件中、星1〜2が#{low}件#{top ? "／「#{top['label']}」に関する低評価: #{top['count']}件" : ''}",
                        '一番多い不満から順に直し、直したことを返信とリリースノートで伝える')
      end

      list
    end

    # ---- Webサービス ----

    def web_findings
      page = @signals['page'] || {}
      tech = @signals['technical'] || {}
      list = []

      unless tech['https']
        list << finding('web_no_https', 'technical', 'high', 'HTTPSで配信されていない',
                        '通信が暗号化されず、ブラウザに「保護されていない通信」と表示されます。',
                        'URLが http:// で始まっている',
                        'HTTPSを有効にし、httpからhttpsへリダイレクトする')
      end

      unless page['has_viewport']
        list << finding('web_no_viewport', 'technical', 'high', 'スマホ表示の設定がない',
                        'viewportの指定がないと、スマホで文字が小さく表示されます。',
                        '<meta name="viewport"> が見つからない',
                        '<meta name="viewport" content="width=device-width, initial-scale=1"> を追加する')
      end

      if page['title'].blank?
        list << finding('web_no_title', 'marketing', 'medium', 'ページタイトルがない',
                        '検索結果やブラウザのタブに表示される名前がありません。',
                        '<title> が空',
                        'サービス名と一番の価値を含むタイトルを付ける')
      elsif page['title'].length > 60
        list << finding('web_long_title', 'marketing', 'low', 'ページタイトルが長い',
                        '長いタイトルは検索結果で途中から省略されます。',
                        "タイトル: #{page['title'].length}文字",
                        '大事な言葉を前に寄せて、短くまとめる')
      end

      if page['meta_description'].blank?
        list << finding('web_no_description', 'marketing', 'medium', 'ページの説明文（meta description）がない',
                        '検索結果に表示される説明文を自分で決められていません。',
                        '<meta name="description"> が見つからない',
                        '誰のどんな困りごとを解決するかを、短い文で書く')
      end

      h1 = Array(page['h1'])
      if h1.empty?
        list << finding('web_no_h1', 'marketing', 'medium', '見出し（h1）がない',
                        '最初に目に入る見出しで、何のサービスかが伝わりにくくなります。',
                        '<h1> が見つからない',
                        'ファーストビューに、サービスの価値を一言で表す見出しを置く')
      end

      if Array(page['cta_texts']).empty?
        list << finding('web_no_cta', 'marketing', 'medium', '登録・利用開始のボタンが見当たらない',
                        '興味を持った人が次に何をすればよいかが伝わりません。',
                        '「無料で始める」「登録」などのボタンやリンクが見つからない',
                        'ファーストビューに、行動を促すボタンを1つはっきり置く')
      end

      unless page['has_pricing_mention']
        list << finding('web_no_pricing', 'marketing', 'low', '料金の情報が見当たらない',
                        '料金がわからないと、試す前に離れてしまう人がいます。',
                        'ページ内に料金・プラン・無料などの言葉が見つからない',
                        '無料で使える範囲と有料プランの価格を、ページ内に明記する')
      end

      if page['og_title'].blank? || page['og_image'].blank?
        list << finding('web_no_ogp', 'marketing', 'low', 'SNSでシェアされたときの見え方が未設定',
                        'SNSでシェアされたときに、画像やタイトルが表示されないことがあります。',
                        "og:title: #{page['og_title'].present? ? 'あり' : 'なし'}／og:image: #{page['og_image'].present? ? 'あり' : 'なし'}",
                        'og:title・og:description・og:image を設定する')
      end

      images = page['image_count'].to_i
      missing_alt = page['images_missing_alt'].to_i
      if images.positive? && missing_alt.to_f / images > 0.3
        list << finding('web_missing_alt', 'technical', 'medium', '画像の代替テキスト（alt）が足りない',
                        '画面読み上げを使う人に画像の内容が伝わらず、検索エンジンにも伝わりにくくなります。',
                        "画像#{images}枚中、altなし#{missing_alt}枚",
                        '内容のある画像にはaltで説明を付け、装飾の画像には alt="" を付ける')
      end

      if page['lang'].blank?
        list << finding('web_no_lang', 'technical', 'low', 'ページの言語指定がない',
                        '読み上げソフトや翻訳機能が言語を正しく判断できません。',
                        '<html lang> が未設定',
                        '<html lang="ja"> のように言語を指定する')
      end

      ms = tech['response_ms'].to_i
      if ms >= 3000
        list << finding('web_slow', 'technical', 'medium', 'ページの応答が遅い',
                        '表示まで時間がかかると、内容を見る前に離れる人が増えます。',
                        "HTMLの取得にかかった時間: #{ms}ミリ秒（計測した1回分）",
                        'サーバーの応答時間を見直し、キャッシュやCDNを使う')
      end

      missing = Array(tech['security_headers_missing'])
      unless tech['frame_protected']
        missing += ['X-Frame-Options（または CSP の frame-ancestors）']
      end
      if missing.size >= 3
        list << finding('web_security_headers', 'technical', 'medium', 'セキュリティ関連のヘッダーが不足している',
                        '基本的な防御の設定が足りず、クリックジャッキングなどの攻撃に弱くなります。',
                        "未設定: #{missing.join('、')}",
                        'ホスティングやフレームワークの設定で、セキュリティヘッダーをまとめて追加する')
      end

      list
    end

    def parse_time(value)
      Time.zone.parse(value.to_s)
    rescue ArgumentError
      nil
    end
  end
end

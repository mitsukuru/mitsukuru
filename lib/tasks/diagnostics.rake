namespace :diagnostics do
  SEED_APPS_FILE = Rails.root.join('config/diagnostics_seed_apps.yml')

  # 公開データだけで診断して、比較データとして貯める（AIは使わない）
  def collect_ios_apps(ids)
    ids.each do |app_id|
      diagnosis = Diagnosis.create!(
        target_kind: 'ios_app',
        target_key: app_id.to_s,
        target_url: "https://apps.apple.com/jp/app/id#{app_id}"
      )
      Diagnostics::Runner.new(diagnosis, use_ai: false).call
      puts "#{app_id}: #{diagnosis.status}#{" (#{diagnosis.error_message})" if diagnosis.error_message}"
      sleep 1 # Appleの公開APIに負荷をかけないよう間隔をあける
    end
  end

  desc '比較データを集めるため、App StoreのアプリIDを指定して公開データだけで診断する（AIは使わない）。例: rails "diagnostics:collect_ios[123,456]"'
  task :collect_ios, [:ids] => :environment do |_task, args|
    ids = ([args[:ids]] + args.extras).compact.flat_map { |v| v.to_s.split(/[\s,]+/) }.reject(&:blank?)
    abort 'アプリIDを指定してください' if ids.empty?

    collect_ios_apps(ids)
  end

  desc "config/diagnostics_seed_apps.yml のジャンルの候補をまとめて診断する。例: rails \"diagnostics:collect_seed[finance]\""
  task :collect_seed, [:genre] => :environment do |_task, args|
    seeds = YAML.safe_load_file(SEED_APPS_FILE)
    genre = args[:genre].to_s
    abort "ジャンルを指定してください（#{seeds.keys.join(' / ')}）" unless seeds.key?(genre)

    apps = seeds.dig(genre, 'apps')
    puts "#{seeds.dig(genre, 'label')}：#{apps.size}本を診断します"
    collect_ios_apps(apps.map { |app| app['id'] })
  end

  desc '集めた比較データと診断結果を確かめる（ジャンル・規模ごとの件数と、各規模1件ずつの結果）。例: rails diagnostics:report'
  task report: :environment do
    band_labels = { 'small' => '小', 'medium' => '中', 'large' => '大' }
    scope_labels = { 'same_genre_and_scale' => '同じジャンル・同じ規模', 'same_genre' => '同じジャンル（規模は混在）' }
    band_of = ->(d) { Diagnostics::Benchmark.scale_band(d.result.dig('metrics', 'rating_count')) }

    latest = Diagnosis.succeeded.where(target_kind: 'ios_app').order(completed_at: :desc).to_a
                      .uniq(&:target_key).select { |d| d.result.is_a?(Hash) }
    abort 'iOSアプリの診断結果がまだありません' if latest.empty?

    puts '== 比較データの集まり具合（評価の数で 小:100件未満 / 中:1,000件未満 / 大:それ以上。比較には5件以上が必要）'
    latest.group_by(&:genre).each do |genre, items|
      counts = items.group_by(&band_of).transform_values(&:size)
      puts "#{genre}: " + band_labels.map { |key, label| "#{label} #{counts[key].to_i}件" }.join(' / ')
    end

    puts
    puts '== 診断結果のサンプル（ジャンル・規模ごとに1件）'
    latest.group_by(&:genre).each do |genre, items|
      items.group_by(&band_of).sort_by { |band, _| band_labels.keys.index(band) }.each do |band, group|
        d = group.first
        r = d.as_api_json[:result]
        bench = r['benchmark'] || {}
        puts
        puts "[#{genre}・#{band_labels[band]}] #{r.dig('subject', 'name')}（#{d.target_key}）"
        puts '  点数: ' + Array(r['scores']).map { |s| "#{s['label']} #{s['score']}" }.join(' / ')
        if bench['available']
          detail = Array(bench['items']).map { |i| "#{i['label']} #{i['mine']}（中央値 #{i['median']}）" }.join('、')
          puts "  比較: #{scope_labels.fetch(bench['scope'], bench['scope'])}の#{bench['peer_count']}件と比較 … #{detail}"
        else
          puts "  比較: なし（#{bench['message']}）"
        end
        Array(r['top_improvements']).first(3).each_with_index do |t, i|
          puts "  改善#{i + 1}: #{t['title']}"
        end
        reviews = d.signals.is_a?(Hash) ? (d.signals['reviews'] || {}) : {}
        line = "  レビュー: 取得 #{reviews['fetched_count'].to_i}件（低評価 #{reviews['low_rating_count'].to_i}件）"
        line += " ※取得エラー: #{Array(reviews['fetch_errors']).first}" if Array(reviews['fetch_errors']).any?
        puts line
        topics = Array(r['review_topics']).map { |t| "#{t['label']} #{t['count']}" }
        puts "  低評価の不満: #{topics.any? ? topics.join('、') : 'なし'}"
      end
    end
  end
end

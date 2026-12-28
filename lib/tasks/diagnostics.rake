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
end

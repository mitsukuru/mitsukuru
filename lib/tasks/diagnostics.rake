namespace :diagnostics do
  desc '比較データを集めるため、App StoreのアプリIDを指定して公開データだけで診断する（AIは使わない）。例: rails "diagnostics:collect_ios[123,456]"'
  task :collect_ios, [:ids] => :environment do |_task, args|
    ids = ([args[:ids]] + args.extras).compact.flat_map { |v| v.to_s.split(/[\s,]+/) }.reject(&:blank?)
    abort 'アプリIDを指定してください' if ids.empty?

    ids.each do |app_id|
      diagnosis = Diagnosis.create!(
        target_kind: 'ios_app',
        target_key: app_id,
        target_url: "https://apps.apple.com/jp/app/id#{app_id}"
      )
      Diagnostics::Runner.new(diagnosis, use_ai: false).call
      puts "#{app_id}: #{diagnosis.status}#{" (#{diagnosis.error_message})" if diagnosis.error_message}"
      sleep 1 # Appleの公開APIに負荷をかけないよう間隔をあける
    end
  end
end

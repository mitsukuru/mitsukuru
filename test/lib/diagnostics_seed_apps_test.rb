require "test_helper"

class DiagnosticsSeedAppsTest < ActiveSupport::TestCase
  test "比較データの候補はジャンルごとにIDが数字で重複がない" do
    seeds = YAML.safe_load_file(Rails.root.join('config/diagnostics_seed_apps.yml'))

    assert_equal %w[finance travel], seeds.keys
    seeds.each do |genre, data|
      ids = data['apps'].map { |app| app['id'].to_s }
      assert ids.all? { |id| id.match?(/\A\d+\z/) }, "#{genre} に数字でないIDがある"
      assert_equal ids.uniq.size, ids.size, "#{genre} にIDの重複がある"
      assert ids.size >= 15, "#{genre} は比較に使えるだけの数（15本以上）を入れる"
    end
  end
end

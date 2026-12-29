# ホーム画面（プロダクト／相談のタブ）に出すデータ。
#   1. 月ごとの売上・ユーザー数（開発者本人が入力する。外部サービスとの連携で確かめる仕組みは後で足す）
#   2. 売上を公開するかどうか（非公開にすると、ほかの人には「非公開」と出る）
#   3. AI診断の結果から出す相談と、その回答。投稿者が「解決した」を押すと解決済みになる
class AddHomeFeedData < ActiveRecord::Migration[7.0]
  def change
    add_column :posts, :revenue_public, :boolean, default: true, null: false

    create_table :product_metrics do |t|
      t.references :post, null: false, foreign_key: true
      t.date :month, null: false
      t.bigint :revenue
      t.integer :users_count
      t.timestamps
    end
    add_index :product_metrics, [:post_id, :month], unique: true

    create_table :consultations do |t|
      t.references :user, null: false, foreign_key: true
      t.references :post, foreign_key: true
      t.references :diagnosis, foreign_key: true
      t.string :finding_id
      t.string :title, null: false
      t.text :body
      t.text :context
      t.integer :answers_count, default: 0, null: false
      t.datetime :solved_at
      t.timestamps
    end
    add_index :consultations, :created_at

    create_table :consultation_answers do |t|
      t.references :consultation, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.text :body, null: false
      t.timestamps
    end
  end
end

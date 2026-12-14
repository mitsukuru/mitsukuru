class CreateDiagnoses < ActiveRecord::Migration[7.0]
  def change
    create_table :diagnoses do |t|
      # URLで共有するための推測できない識別子（連番IDは外に出さない）
      t.string :token, null: false
      t.references :post, foreign_key: true
      t.references :user, foreign_key: true
      t.string :target_kind, null: false # ios_app / web_service
      t.string :target_key, null: false  # App StoreのアプリID、または正規化したURL
      t.string :target_url, null: false
      t.string :status, null: false, default: 'pending' # pending / running / succeeded / failed
      t.string :error_message
      # 同じ対象を短期間に何度も分析しないための目印（iOSはバージョン、Webは日付）
      t.string :snapshot_key
      t.string :genre # 同ジャンル比較用（iOSはApp Storeのジャンル）
      t.text :signals # 収集した公開データと、ルールによる所見（JSON）
      t.text :result  # 観点別の評価、改善トップ3、比較（JSON）
      t.string :ai_model
      t.boolean :ai_used, null: false, default: false
      # 送信元IPのハッシュ（未ログイン時の回数制限用。IPそのものは保存しない）
      t.string :requester_digest
      t.datetime :completed_at
      t.timestamps
    end
    add_index :diagnoses, :token, unique: true
    add_index :diagnoses, [:target_kind, :target_key, :created_at]
    add_index :diagnoses, [:target_kind, :genre]
    add_index :diagnoses, [:requester_digest, :created_at]
  end
end

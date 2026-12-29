# v3（企業によるスカウト）で作り直さずに済むよう、次の3つを先に入れる。
# 今の動作は変えない（投稿は全体に公開のまま、記録は企業の人が見たときだけ）。
#   1. 項目ごとの公開範囲：本人だけ（private）／全体に公開（public）／企業にだけ公開（companies）
#   2. アカウント種別：個人（individual）と企業（company）。企業は組織に所属し、複数人で使う
#   3. 閲覧の記録：誰がどの実績を見たか
class AddVisibilityAndOrganizations < ActiveRecord::Migration[7.0]
  def change
    add_column :posts, :visibility, :string, null: false, default: 'public'
    add_index :posts, :visibility

    # 診断はURLを知っている本人だけが見られる今の状態を private とする
    add_column :diagnoses, :visibility, :string, null: false, default: 'private'

    add_column :users, :account_type, :string, null: false, default: 'individual'

    create_table :organizations do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.timestamps
    end
    add_index :organizations, :slug, unique: true

    create_table :organization_memberships do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :role, null: false, default: 'member'
      t.timestamps
    end
    add_index :organization_memberships, [:organization_id, :user_id], unique: true

    create_table :content_views do |t|
      t.references :viewer, foreign_key: { to_table: :users }
      t.references :organization, foreign_key: true
      t.references :viewable, polymorphic: true, null: false
      t.datetime :created_at, null: false
    end
    add_index :content_views, [:viewable_type, :viewable_id, :created_at], name: 'index_content_views_on_viewable_and_time'
  end
end

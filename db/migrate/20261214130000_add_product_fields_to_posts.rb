class AddProductFieldsToPosts < ActiveRecord::Migration[7.0]
  def change
    # 投稿を「プロダクト」として扱うための項目
    add_column :posts, :product_type, :string, null: false, default: 'other'
    add_column :posts, :app_store_url, :string
    add_column :posts, :app_store_id, :string
    add_column :posts, :web_url, :string
    add_index :posts, :product_type
    add_index :posts, :app_store_id
  end
end

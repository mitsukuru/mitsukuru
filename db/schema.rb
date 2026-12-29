# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.0].define(version: 2026_12_29_150000) do
  create_table "authentications", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "access_token"
    t.text "access_token_secret"
    t.index ["provider", "uid"], name: "index_authentications_on_provider_and_uid"
  end

  create_table "comments", force: :cascade do |t|
    t.integer "post_id", null: false
    t.integer "user_id", null: false
    t.text "content"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id"], name: "index_comments_on_post_id"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "consultation_answers", force: :cascade do |t|
    t.integer "consultation_id", null: false
    t.integer "user_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["consultation_id"], name: "index_consultation_answers_on_consultation_id"
    t.index ["user_id"], name: "index_consultation_answers_on_user_id"
  end

  create_table "consultations", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "post_id"
    t.integer "diagnosis_id"
    t.string "finding_id"
    t.string "title", null: false
    t.text "body"
    t.text "context"
    t.integer "answers_count", default: 0, null: false
    t.datetime "solved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_consultations_on_created_at"
    t.index ["diagnosis_id"], name: "index_consultations_on_diagnosis_id"
    t.index ["post_id"], name: "index_consultations_on_post_id"
    t.index ["user_id"], name: "index_consultations_on_user_id"
  end

  create_table "content_views", force: :cascade do |t|
    t.integer "viewer_id"
    t.integer "organization_id"
    t.string "viewable_type", null: false
    t.integer "viewable_id", null: false
    t.datetime "created_at", null: false
    t.index ["organization_id"], name: "index_content_views_on_organization_id"
    t.index ["viewable_type", "viewable_id", "created_at"], name: "index_content_views_on_viewable_and_time"
    t.index ["viewable_type", "viewable_id"], name: "index_content_views_on_viewable"
    t.index ["viewer_id"], name: "index_content_views_on_viewer_id"
  end

  create_table "diagnoses", force: :cascade do |t|
    t.string "token", null: false
    t.integer "post_id"
    t.integer "user_id"
    t.string "target_kind", null: false
    t.string "target_key", null: false
    t.string "target_url", null: false
    t.string "status", default: "pending", null: false
    t.string "error_message"
    t.string "snapshot_key"
    t.string "genre"
    t.text "signals"
    t.text "result"
    t.string "ai_model"
    t.boolean "ai_used", default: false, null: false
    t.string "requester_digest"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "visibility", default: "private", null: false
    t.index ["post_id"], name: "index_diagnoses_on_post_id"
    t.index ["requester_digest", "created_at"], name: "index_diagnoses_on_requester_digest_and_created_at"
    t.index ["target_kind", "genre"], name: "index_diagnoses_on_target_kind_and_genre"
    t.index ["target_kind", "target_key", "created_at"], name: "index_diagnoses_on_target_kind_and_target_key_and_created_at"
    t.index ["token"], name: "index_diagnoses_on_token", unique: true
    t.index ["user_id"], name: "index_diagnoses_on_user_id"
  end

  create_table "login_codes", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "code_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code_digest"], name: "index_login_codes_on_code_digest", unique: true
    t.index ["user_id"], name: "index_login_codes_on_user_id"
  end

  create_table "messages", force: :cascade do |t|
    t.integer "sender_id", null: false
    t.integer "receiver_id", null: false
    t.text "content"
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["receiver_id"], name: "index_messages_on_receiver_id"
    t.index ["sender_id"], name: "index_messages_on_sender_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.integer "user_id", null: false
    t.text "message", null: false
    t.string "notification_type", null: false
    t.boolean "read", default: false, null: false
    t.string "target_type"
    t.integer "target_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["target_type", "target_id"], name: "index_notifications_on_target_type_and_target_id"
    t.index ["user_id", "created_at"], name: "index_notifications_on_user_id_and_created_at"
    t.index ["user_id", "read"], name: "index_notifications_on_user_id_and_read"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "organization_memberships", force: :cascade do |t|
    t.integer "organization_id", null: false
    t.integer "user_id", null: false
    t.string "role", default: "member", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "user_id"], name: "index_organization_memberships_on_organization_id_and_user_id", unique: true
    t.index ["organization_id"], name: "index_organization_memberships_on_organization_id"
    t.index ["user_id"], name: "index_organization_memberships_on_user_id"
  end

  create_table "organizations", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_organizations_on_slug", unique: true
  end

  create_table "post_tags", force: :cascade do |t|
    t.integer "post_id", null: false
    t.integer "tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id", "tag_id"], name: "index_post_tags_unique", unique: true
    t.index ["post_id"], name: "index_post_tags_post"
    t.index ["tag_id"], name: "index_post_tags_tag"
  end

  create_table "posts", force: :cascade do |t|
    t.string "title"
    t.text "body"
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.string "image_url"
    t.datetime "published_at"
    t.text "additional_images"
    t.string "repository_name"
    t.string "repository_url"
    t.text "repository_description"
    t.string "product_type", default: "other", null: false
    t.string "app_store_url"
    t.string "app_store_id"
    t.string "web_url"
    t.string "visibility", default: "public", null: false
    t.boolean "revenue_public", default: true, null: false
    t.index ["app_store_id"], name: "index_posts_on_app_store_id"
    t.index ["product_type"], name: "index_posts_on_product_type"
    t.index ["user_id"], name: "index_posts_on_user_id"
    t.index ["visibility"], name: "index_posts_on_visibility"
  end

  create_table "product_metrics", force: :cascade do |t|
    t.integer "post_id", null: false
    t.date "month", null: false
    t.bigint "revenue"
    t.integer "users_count"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id", "month"], name: "index_product_metrics_on_post_id_and_month", unique: true
    t.index ["post_id"], name: "index_product_metrics_on_post_id"
  end

  create_table "reactions", force: :cascade do |t|
    t.integer "post_id", null: false
    t.integer "user_id", null: false
    t.string "emoji_name", limit: 50, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id", "emoji_name"], name: "index_reactions_post_emoji"
    t.index ["post_id", "user_id", "emoji_name"], name: "index_reactions_unique", unique: true
    t.index ["user_id", "created_at"], name: "index_reactions_user_timeline"
  end

  create_table "tags", force: :cascade do |t|
    t.string "name", limit: 50, null: false
    t.string "color", limit: 7, default: "#3b82f6"
    t.text "description"
    t.integer "posts_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
    t.index ["posts_count"], name: "index_tags_on_posts_count"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "crypted_password"
    t.string "salt"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "remote_avatar_url"
    t.string "name"
    t.boolean "onboarding_completed", default: false
    t.datetime "first_login_at"
    t.string "api_token"
    t.string "account_type", default: "individual", null: false
    t.index ["api_token"], name: "index_users_on_api_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "comments", "posts"
  add_foreign_key "comments", "users"
  add_foreign_key "consultation_answers", "consultations"
  add_foreign_key "consultation_answers", "users"
  add_foreign_key "consultations", "diagnoses"
  add_foreign_key "consultations", "posts"
  add_foreign_key "consultations", "users"
  add_foreign_key "content_views", "organizations"
  add_foreign_key "content_views", "users", column: "viewer_id"
  add_foreign_key "diagnoses", "posts"
  add_foreign_key "diagnoses", "users"
  add_foreign_key "login_codes", "users"
  add_foreign_key "messages", "users", column: "receiver_id"
  add_foreign_key "messages", "users", column: "sender_id"
  add_foreign_key "notifications", "users"
  add_foreign_key "organization_memberships", "organizations"
  add_foreign_key "organization_memberships", "users"
  add_foreign_key "post_tags", "posts"
  add_foreign_key "post_tags", "tags"
  add_foreign_key "posts", "users"
  add_foreign_key "product_metrics", "posts"
  add_foreign_key "reactions", "posts"
  add_foreign_key "reactions", "users"
end

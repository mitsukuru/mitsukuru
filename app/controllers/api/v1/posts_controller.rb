class Api::V1::PostsController < ApplicationController
  ALLOWED_IMAGE_EXTENSIONS = %w[jpg jpeg png gif webp].freeze
  MAX_IMAGE_SIZE = 5.megabytes
  MAX_ADDITIONAL_IMAGES = 10

  # 作成・更新・削除はログイン必須。リクエストの user_data からユーザーを決めることはしない。
  before_action :require_login, only: [:create, :update, :destroy]
  before_action :set_post, only: [:show, :update, :destroy]
  before_action :check_post_owner, only: [:update, :destroy]

  def index
    posts = Post.visible_to(current_user).includes(:user, :tags).order(published_at: :desc)
    
    # リアクションデータとコメント数を一括取得（N+1問題対策）
    post_ids = posts.pluck(:id)
    reactions_data = Reaction.stats_for_posts(post_ids)
    comments_counts = Comment.where(post_id: post_ids).group(:post_id).count
    
    # ログインユーザーのリアクション状態を一括取得
    user_reactions_data = {}
    if current_user
      post_ids.each do |post_id|
        user_reactions_data[post_id] = Reaction.user_reactions_for_post(post_id, current_user.id)
      end
    end
    
    posts_data = posts.map do |post|
      post.as_json(
        include: { 
          user: { only: [:id, :name, :remote_avatar_url] },
          tags: { only: [:id, :name] }
        },
        methods: [:all_images]
      ).merge(
        comments_count: comments_counts[post.id] || 0,
        reactions: reactions_data[post.id] || {},
        user_reactions: user_reactions_data[post.id] || {}
      )
    end
    
    render json: { 
      status: 200, 
      posts: posts_data
    }
  end

  def show
    ContentView.record(viewable: @post, viewer: current_user)
    render json: { 
      status: 200, 
      post: @post.as_json(
        include: { 
          user: { only: [:id, :name, :remote_avatar_url] },
          tags: { only: [:id, :name] }
        },
        methods: [:all_images]
      ).merge(owner_metrics_json(@post))
    }
  end

  def create
    additional_files = Array(params.dig(:post, :additional_image_files)).compact_blank
    image_errors = validate_additional_images(additional_files)
    if image_errors.any?
      render json: { status: 422, errors: image_errors }, status: :unprocessable_entity
      return
    end

    # タグを除外したパラメータでPostを作成
    post_params_without_tags = permit_params.except(:tags)
    post = current_user.posts.build(post_params_without_tags)
    post.published_at = Time.zone.now
    metric = metric_for(post)
    if metric&.invalid?
      render json: { status: 422, errors: metric.errors.full_messages }, status: :unprocessable_entity
      return
    end

    # 最初にメイン投稿を保存
    if post.save
      metric&.save!
      # 追加画像の処理（投稿保存後にIDが確定してから）
      if additional_files.any?
        additional_paths = additional_files.map { |file| store_additional_image(post, file) }
        post.update(additional_images: additional_paths)
      end
      
      # タグの処理
      if params[:post][:tags].present?
        Rails.logger.info "Processing tags: #{params[:post][:tags].inspect}"
        tag_names = params[:post][:tags]
        tag_objects = []
        
        tag_names.each do |tag_name|
          next if tag_name.blank?
          Rails.logger.info "Creating/finding tag: #{tag_name}"
          tag = Tag.find_or_create_by(name: tag_name.strip.downcase)
          Rails.logger.info "Tag created/found: #{tag.inspect} (class: #{tag.class})"
          tag_objects << tag
        end
        
        # 一度にすべてのタグを関連付け
        post.tags = tag_objects
        Rails.logger.info "Final post tags: #{post.tags.pluck(:name)}"
      else
        Rails.logger.info "No tags received in params"
      end
      
      render json: { 
        status: 201, 
        post: post.as_json(
          include: { 
            user: { only: [:id, :name, :remote_avatar_url] },
            tags: { only: [:id, :name] }
          },
          methods: [:all_images]
        )
      }, status: :created
    else
      render json: { 
        status: 422, 
        errors: post.errors.full_messages 
      }, status: :unprocessable_entity
    end
  end

  def update
    # タグを除外したパラメータで更新
    post_params_without_tags = permit_params.except(:tags)
    metric = metric_for(@post)
    if metric&.invalid?
      render json: { status: 422, errors: metric.errors.full_messages }, status: :unprocessable_entity
      return
    end
    if @post.update(post_params_without_tags)
      metric&.save!
      # タグの更新処理
      if params[:post][:tags].present?
        @post.tags.clear  # 既存のタグをクリア
        tag_names = params[:post][:tags]
        tag_objects = []
        tag_names.each do |tag_name|
          next if tag_name.blank?
          tag = Tag.find_or_create_by(name: tag_name.strip.downcase)
          tag_objects << tag
        end
        @post.tags = tag_objects
      end
      
      render json: { 
        status: 200, 
        post: @post.as_json(
          include: { 
            user: { only: [:id, :name, :remote_avatar_url] },
            tags: { only: [:id, :name] }
          }
        ).merge(owner_metrics_json(@post))
      }
    else
      render json: { 
        status: 422, 
        errors: @post.errors.full_messages 
      }, status: :unprocessable_entity
    end
  end

  def destroy
    if @post.destroy
      render json: { status: 200, message: '投稿を削除しました' }
    else
      render json: { 
        status: 422, 
        message: '投稿の削除に失敗しました' 
      }, status: :unprocessable_entity
    end
  end

  private

  def set_post
    @post = Post.find_by(id: params[:id])
    # 見る権限のない投稿は、存在しないものとして扱う
    @post = nil if @post && !@post.visible_to?(current_user)
    unless @post
      render json: { 
        status: 404, 
        message: '投稿が見つかりません' 
      }, status: :not_found
    end
  end

  def check_post_owner
    unless @post.user == current_user
      render json: { 
        status: 403, 
        message: 'この投稿を編集・削除する権限がありません' 
      }, status: :forbidden
    end
  end

  # 追加画像の検証：枚数・拡張子・Content-Type・サイズ
  def validate_additional_images(files)
    errors = []
    errors << "追加画像は#{MAX_ADDITIONAL_IMAGES}枚までです" if files.size > MAX_ADDITIONAL_IMAGES

    files.each do |file|
      unless file.respond_to?(:original_filename) && file.respond_to?(:read)
        errors << '追加画像の形式が正しくありません'
        next
      end

      ext = File.extname(file.original_filename.to_s).delete('.').downcase
      errors << "対応していない画像形式です: #{ext.presence || '拡張子なし'}" unless ALLOWED_IMAGE_EXTENSIONS.include?(ext)
      errors << '画像ファイルではありません' unless file.content_type.to_s.start_with?('image/')
      errors << '画像は1枚5MBまでです' if file.size > MAX_IMAGE_SIZE
    end

    errors.uniq
  end

  # 追加画像を保存する。ユーザーが付けたファイル名は使わず、ランダムな名前にする。
  def store_additional_image(post, file)
    ext = File.extname(file.original_filename.to_s).delete('.').downcase
    filename = "#{SecureRandom.hex(16)}.#{ext}"

    upload_dir = Rails.root.join('public', 'uploads', 'post', 'additional_images', post.id.to_s)
    FileUtils.mkdir_p(upload_dir)
    File.binwrite(upload_dir.join(filename), file.read)

    "/uploads/post/additional_images/#{post.id}/#{filename}"
  end

  def permit_params
    params.require(:post).permit(
      :title, :body, :description, :image_url,
      :repository_name, :repository_url, :repository_description,
      :product_type, :app_store_url, :web_url, :revenue_public,
      tags: []
    )
  end

  # 今月の売上・ユーザー数（本人の入力）。post[metrics][revenue] / post[metrics][users_count] で受け取る。
  # 送られてこなければ何もしない。新しい月に両方空なら記録を作らない。
  def metric_for(post)
    input = params.dig(:post, :metrics)
    return nil unless input.respond_to?(:key?)

    month = Date.current.beginning_of_month
    metric = post.persisted? ? ProductMetric.find_or_initialize_by(post_id: post.id, month: month) : ProductMetric.new(post: post, month: month)
    metric.revenue = normalize_number(input[:revenue]) if input.key?(:revenue)
    metric.users_count = normalize_number(input[:users_count]) if input.key?(:users_count)
    return nil if metric.new_record? && metric.revenue.nil? && metric.users_count.nil?

    metric
  end

  # 「48,000」のような区切りや前後の空白は取り除く。空なら未入力（nil）。
  def normalize_number(value)
    value.to_s.delete(',').strip.presence
  end

  # 投稿者本人にだけ、今月入力した数字を返す
  def owner_metrics_json(post)
    return {} unless current_user && post.user_id == current_user.id

    metric = post.product_metrics.find_by(month: Date.current.beginning_of_month)
    { current_metrics: { revenue: metric&.revenue, users_count: metric&.users_count } }
  end
end

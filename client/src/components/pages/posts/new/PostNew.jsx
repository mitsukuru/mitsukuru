import { useState, useEffect } from 'react';
import styles from './PostNew.module.scss';
import { useNavigate } from "react-router-dom";
import { createPost } from '@/api/postApi';
import { fetchGithubRepositories } from '@/api/githubApi';
import { fetchRepositoryReadme } from '@/api/githubDetailApi';
import { Upload, Send, FileText, Type, Image as ImageIcon, ArrowLeft, X, ChevronLeft, ChevronRight, Github, ExternalLink, Tag } from 'lucide-react';
import useAuth from '@/hooks/useAuth';
import TagInput from '@/components/features/TagInput';
import { safeExternalUrl } from '@/utils/safeUrl';
import ProductFields from '@/components/features/ProductFields';
import ProductMetricsFields from '@/components/features/ProductMetricsFields';

const PostNew = () => {
  const navigate = useNavigate();
  const { isAuthenticated, user, refreshAuth } = useAuth();
  const [formData, setFormData] = useState({
    title: '',
    description: '',
    body: '',
    image_url: null,
    additional_image_files: [],
    github_repository: null, // 選択されたGitHubリポジトリ
    tags: [], // タグの配列
    product_type: 'other', // ios_app / web_service / other
    app_store_url: '',
    web_url: '',
    metrics: { revenue: '', users_count: '' }, // 今月の売上・ユーザー数（任意）
    revenue_public: true,
  }); 
  const [imagePreviews, setImagePreviews] = useState([]); // 複数画像プレビュー用の状態
  const [currentPreviewIndex, setCurrentPreviewIndex] = useState(0);
  const [repositories, setRepositories] = useState([]); // GitHubリポジトリリスト
  const [loadingRepositories, setLoadingRepositories] = useState(false);
  const [showRepositorySelector, setShowRepositorySelector] = useState(false);

  useEffect(() => {
    const checkAuth = async () => {
      if (!isAuthenticated) {
        // サーバーの認証状態を確認
        try {
          await refreshAuth();
        } catch (error) {
          console.error('認証状態の確認に失敗:', error);
          navigate('/sign_in');
        }
      }
    };
    
    checkAuth();
  }, [isAuthenticated, navigate, refreshAuth]);

  // GitHubリポジトリを取得
  const loadGithubRepositories = async () => {
    if (!isAuthenticated || !user) {
      alert('GitHubリポジトリを取得するには認証が必要です');
      return;
    }

    setLoadingRepositories(true);
    
    try {
      const data = await fetchGithubRepositories();
      setRepositories(data.repositories || []);
      setShowRepositorySelector(true);
    } catch (error) {
      console.error('GitHubリポジトリの取得に失敗:', error);
      console.error('Error details:', {
        status: error.response?.status,
        statusText: error.response?.statusText,
        data: error.response?.data,
        message: error.message
      });
      
      if (error.response?.status === 401) {
        alert('GitHub認証が必要です。再度サインインしてください。');
      } else {
        console.log(error);
        alert('GitHubリポジトリの取得に失敗しました');
      }
    } finally {
      setLoadingRepositories(false);
    }
  };

  // リポジトリを選択
  const selectRepository = async (repository) => {
    setFormData(prev => ({
      ...prev,
      github_repository: repository,
      title: repository.name, // リポジトリ名をプロダクト名として自動入力
      description: repository.description || `${repository.name}のプロダクト説明`, // リポジトリの説明を概要として自動入力
    }));
    setShowRepositorySelector(false);
    
    // READMEを取得して詳細説明に自動入力
    try {
      const ownerAndRepo = repository.full_name.split('/');
      const [owner, repo] = ownerAndRepo;
      console.log(`=== README Fetch Debug ===`);
      console.log(`Repository: ${repository.full_name}`);
      console.log(`Owner: ${owner}, Repo: ${repo}`);
      console.log(`Fetching README for ${owner}/${repo}`);
      
      const readmeData = await fetchRepositoryReadme(owner, repo);
      console.log('README API response:', readmeData);
      
      if (readmeData && readmeData.readme && readmeData.readme.content) {
        console.log('README content length:', readmeData.readme.content.length);
        console.log('README content preview:', readmeData.readme.content.substring(0, 200));
        setFormData(prev => ({
          ...prev,
          body: readmeData.readme.content // READMEの内容を詳細説明に設定
        }));
        console.log('README successfully loaded into description');
      } else {
        console.log('README data structure issue:', {
          hasReadmeData: !!readmeData,
          hasReadmeProperty: !!(readmeData && readmeData.readme),
          hasContent: !!(readmeData && readmeData.readme && readmeData.readme.content)
        });
      }
    } catch (error) {
      console.error('README取得に失敗:', error);
      console.error('Error details:', {
        status: error.response?.status,
        statusText: error.response?.statusText,
        data: error.response?.data,
        message: error.message
      });
    }
  };

  // リポジトリ選択をクリア
  const clearRepositorySelection = () => {
    setFormData(prev => ({
      ...prev,
      github_repository: null,
    }));
  };

  // タグの変更ハンドラー
  const handleTagsChange = (newTags) => {
    setFormData(prev => ({
      ...prev,
      tags: newTags
    }));
  };

  const handleChange = ({ target: { name, value, files } }) => {
    if (name === 'image_files' && files.length > 0) {
      // 複数画像の処理
      const fileArray = Array.from(files);
      const imageFiles = fileArray.slice(0, 6); // 最大6枚まで
      
      setFormData((prev) => ({
        ...prev,
        image_url: imageFiles[0] || null,
        additional_image_files: imageFiles.slice(1),
      }));

      // 画像プレビューの設定
      const previewUrls = imageFiles.map(file => URL.createObjectURL(file));
      setImagePreviews(previewUrls);
      setCurrentPreviewIndex(0);
    } else {
      setFormData((prev) => ({
        ...prev,
        [name]: value,
      }));
    }
  };

  // 画像を削除する関数
  const removeImage = (index) => {
    const newPreviews = imagePreviews.filter((_, i) => i !== index);
    setImagePreviews(newPreviews);
    
    if (index === 0) {
      // メイン画像を削除
      setFormData(prev => ({
        ...prev,
        image_url: prev.additional_image_files[0] || null,
        additional_image_files: prev.additional_image_files.slice(1),
      }));
    } else {
      // 追加画像を削除
      setFormData(prev => ({
        ...prev,
        additional_image_files: prev.additional_image_files.filter((_, i) => i !== index - 1),
      }));
    }
    
    if (currentPreviewIndex >= newPreviews.length) {
      setCurrentPreviewIndex(Math.max(0, newPreviews.length - 1));
    }
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    
    if (!isAuthenticated || !user) {
      alert('ログインが必要です');
      navigate('/sign_in');
      return;
    }
    
    // FormDataを作成
    const formDataToSend = new FormData();
    formDataToSend.append('post[title]', formData.title);
    formDataToSend.append('post[description]', formData.description);
    formDataToSend.append('post[body]', formData.body);
    
    // メイン画像
    if (formData.image_url) {
      formDataToSend.append('post[image_url]', formData.image_url);
    }
    
    // 追加画像
    formData.additional_image_files.forEach((file) => {
      formDataToSend.append(`post[additional_image_files][]`, file);
    });
    
    // タグを追加（デバッグログ付き）
    console.log('Tags to be sent:', formData.tags);
    formData.tags.forEach((tag) => {
      formDataToSend.append('post[tags][]', tag);
      console.log('Added tag to FormData:', tag);
    });
    
    // プロダクトの種類と診断に使うURL（認証は Authorization ヘッダーで行う）
    formDataToSend.append('post[product_type]', formData.product_type);
    if (formData.product_type === 'ios_app') {
      formDataToSend.append('post[app_store_url]', formData.app_store_url);
    }
    if (formData.product_type === 'web_service') {
      formDataToSend.append('post[web_url]', formData.web_url);
    }

    // 今月の売上・ユーザー数と、売上を公開するか
    formDataToSend.append('post[metrics][revenue]', formData.metrics.revenue);
    formDataToSend.append('post[metrics][users_count]', formData.metrics.users_count);
    formDataToSend.append('post[revenue_public]', formData.revenue_public ? 'true' : 'false');

    // GitHubリポジトリ情報を追加（データベースカラム名に合わせる）
    if (formData.github_repository) {
      formDataToSend.append('post[repository_name]', formData.github_repository.name);
      formDataToSend.append('post[repository_url]', formData.github_repository.html_url);
      formDataToSend.append('post[repository_description]', formData.github_repository.description || '');
    }

    try {
      console.log('Sending post request...');
      const response = await createPost(formDataToSend);
      console.log('投稿成功:', response);
      navigate("/home", { state: { showSuccessModal: true } });
    } catch (error) {
      console.error('投稿エラー:', error);
      console.error('Error response:', error.response);
      console.error('Error data:', error.response?.data);
      console.error('Error status:', error.response?.status);
      
      if (error.response?.status === 401) {
        alert('認証に失敗しました。再度ログインしてください。');
        navigate('/sign_in');
      } else if (error.response?.status === 422) {
        const messages = error.response.data?.errors;
        alert(`投稿に失敗しました:\n${Array.isArray(messages) ? messages.join('\n') : JSON.stringify(error.response.data)}`);
      } else {
        alert(`投稿に失敗しました: ${error.message}`);
      }
    }
  };

  return (
    <div className={styles.container}>
      <div className={styles.header}>
        <button onClick={() => navigate('/home')} className={styles.backButton}>
          <ArrowLeft size={20} />
        </button>
        <h1 className={styles.title}>新しいプロダクトを投稿</h1>
      </div>
      
      <form onSubmit={handleSubmit} className={styles.form}>
        {/* GitHubリポジトリ選択 */}
        <div className={styles.formGroup}>
          <label className={styles.label}>
            <Github className={styles.labelIcon} size={16} />
            GitHubリポジトリ（オプション）
          </label>
          {formData.github_repository ? (
            <div className={styles.selectedRepository}>
              <div className={styles.repositoryInfo}>
                <div className={styles.repositoryName}>
                  <Github size={16} />
                  {formData.github_repository.name}
                </div>
                <div className={styles.repositoryDescription}>
                  {formData.github_repository.description || 'No description'}
                </div>
                <a 
                  href={safeExternalUrl(formData.github_repository.html_url) || undefined} 
                  target="_blank" 
                  rel="noopener noreferrer"
                  className={styles.repositoryLink}
                >
                  <ExternalLink size={14} />
                  GitHubで開く
                </a>
              </div>
              <button 
                type="button" 
                onClick={clearRepositorySelection}
                className={styles.clearRepositoryButton}
              >
                <X size={16} />
              </button>
            </div>
          ) : (
            <button 
              type="button" 
              onClick={loadGithubRepositories}
              disabled={loadingRepositories}
              className={styles.repositorySelectButton}
            >
              <Github size={16} />
              {loadingRepositories ? 'リポジトリを取得中...' : 'GitHubリポジトリから選択'}
            </button>
          )}
        </div>

        <ProductFields
          productType={formData.product_type}
          appStoreUrl={formData.app_store_url}
          webUrl={formData.web_url}
          onChange={(name, value) => setFormData((prev) => ({ ...prev, [name]: value }))}
        />

        <ProductMetricsFields
          revenue={formData.metrics.revenue}
          usersCount={formData.metrics.users_count}
          revenuePublic={formData.revenue_public}
          onChange={(name, value) =>
            setFormData((prev) =>
              name === 'revenue_public'
                ? { ...prev, revenue_public: value }
                : { ...prev, metrics: { ...prev.metrics, [name]: value } }
            )
          }
        />

        <div className={styles.formGroup}>
          <label htmlFor="title" className={styles.label}>
            <Type className={styles.labelIcon} size={16} />
            プロダクト名
          </label>
          <input 
            type="text" 
            id="title"
            name="title" 
            value={formData.title} 
            onChange={handleChange} 
            required 
            placeholder="例）ミツクル" 
            className={styles.input}
          />
        </div>
        
        <div className={styles.formGroup}>
          <label htmlFor="description" className={styles.label}>
            <FileText className={styles.labelIcon} size={16} />
            概要
          </label>
          <input 
            type="text" 
            id="description"
            name="description" 
            value={formData.description} 
            onChange={handleChange} 
            required 
            placeholder="例）個人開発物の投稿アプリ" 
            className={styles.input}
          />
        </div>
        
        <div className={styles.formGroup}>
          <label htmlFor="body" className={styles.label}>
            <FileText className={styles.labelIcon} size={16} />
            詳細説明
          </label>
          <textarea 
            id="body"
            name="body" 
            value={formData.body} 
            onChange={handleChange} 
            required 
            placeholder="プロダクトの詳細な説明を記入してください..." 
            className={styles.textarea}
            rows={6}
          />
        </div>
        
        <div className={styles.formGroup}>
          <label className={styles.label}>
            <Tag className={styles.labelIcon} size={16} />
            タグ
          </label>
          <TagInput 
            tags={formData.tags}
            onChange={handleTagsChange}
            placeholder="プロダクトに関連するタグを追加してください..."
          />
          <div className={styles.tagHint}>
            Enterキーやカンマでタグを追加できます。最大10個まで追加可能です。
          </div>
        </div>
        
        <div className={styles.formGroup}>
          <label className={styles.label}>
            <ImageIcon className={styles.labelIcon} size={16} />
            プロダクト画像
          </label>
          <div className={styles.fileInputContainer}>
            <input 
              type="file" 
              name="image_files" 
              accept="image/*" 
              onChange={handleChange} 
              className={styles.fileInput}
              id="fileInput"
              multiple
            />
            <label htmlFor="fileInput" className={styles.fileInputLabel}>
              <Upload size={16} />
              <span>画像を選択（最大6枚）</span>
            </label>
          </div>
        </div>
        
        {imagePreviews.length > 0 && (
          <div className={styles.previewContainer}>
            <h3 className={styles.previewTitle}>プレビュー ({imagePreviews.length}枚)</h3>
            
            <div className={styles.mainPreview}>
              <div className={styles.previewImage}>
                <img src={imagePreviews[currentPreviewIndex]} alt={`プレビュー ${currentPreviewIndex + 1}`} />
                <button 
                  onClick={() => removeImage(currentPreviewIndex)}
                  className={styles.removeButton}
                  type="button"
                >
                  <X size={20} />
                </button>
                
                {imagePreviews.length > 1 && (
                  <>
                    <button 
                      onClick={() => setCurrentPreviewIndex(prev => 
                        prev > 0 ? prev - 1 : imagePreviews.length - 1
                      )}
                      className={`${styles.previewNavButton} ${styles.prevButton}`}
                      type="button"
                    >
                      <ChevronLeft size={24} />
                    </button>
                    <button 
                      onClick={() => setCurrentPreviewIndex(prev => 
                        prev < imagePreviews.length - 1 ? prev + 1 : 0
                      )}
                      className={`${styles.previewNavButton} ${styles.nextButton}`}
                      type="button"
                    >
                      <ChevronRight size={24} />
                    </button>
                    
                    <div className={styles.previewCounter}>
                      {currentPreviewIndex + 1} / {imagePreviews.length}
                    </div>
                  </>
                )}
              </div>
            </div>
            
            {imagePreviews.length > 1 && (
              <div className={styles.previewThumbnails}>
                {imagePreviews.map((preview, index) => (
                  <div key={index} className={styles.thumbnailContainer}>
                    <img
                      src={preview}
                      alt={`サムネイル ${index + 1}`}
                      className={`${styles.thumbnail} ${index === currentPreviewIndex ? styles.active : ''}`}
                      onClick={() => setCurrentPreviewIndex(index)}
                    />
                    <button 
                      onClick={() => removeImage(index)}
                      className={styles.thumbnailRemove}
                      type="button"
                    >
                      <X size={12} />
                    </button>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}
        
        <div className={styles.submitContainer}>
          <button type="submit" className={styles.submitButton}>
            <Send size={16} />
            投稿する
          </button>
        </div>
      </form>

      {/* GitHubリポジトリ選択モーダル */}
      {showRepositorySelector && (
        <div className={styles.modalOverlay}>
          <div className={styles.modal}>
            <div className={styles.modalHeader}>
              <h2>GitHubリポジトリを選択</h2>
              <button 
                onClick={() => setShowRepositorySelector(false)}
                className={styles.modalCloseButton}
              >
                <X size={20} />
              </button>
            </div>
            <div className={styles.modalContent}>
              {repositories.length === 0 ? (
                <div className={styles.noRepositories}>
                  <Github size={48} />
                  <p>リポジトリが見つかりませんでした</p>
                  <p>GitHubにリポジトリを作成してから再度お試しください</p>
                </div>
              ) : (
                <div className={styles.repositoryList}>
                  {repositories.map((repo) => (
                    <div 
                      key={repo.id} 
                      className={styles.repositoryItem}
                      onClick={() => selectRepository(repo)}
                    >
                      <div className={styles.repositoryItemHeader}>
                        <Github size={16} />
                        <span className={styles.repositoryItemName}>{repo.name}</span>
                        {repo.private && (
                          <span className={styles.privateLabel}>Private</span>
                        )}
                      </div>
                      <div className={styles.repositoryItemDescription}>
                        {repo.description || 'No description provided'}
                      </div>
                      <div className={styles.repositoryItemMeta}>
                        {repo.language && (
                          <span className={styles.language}>
                            <span className={styles.languageDot} style={{backgroundColor: getLanguageColor(repo.language)}}></span>
                            {repo.language}
                          </span>
                        )}
                        <span className={styles.stars}>★ {repo.stargazers_count}</span>
                        <span className={styles.forks}>⑂ {repo.forks_count}</span>
                        <span className={styles.updated}>
                          Updated {new Date(repo.updated_at).toLocaleDateString()}
                        </span>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

// プログラミング言語の色を取得する関数
const getLanguageColor = (language) => {
  const colors = {
    JavaScript: '#f1e05a',
    TypeScript: '#2b7489',
    Python: '#3572A5',
    Java: '#b07219',
    'C++': '#f34b7d',
    'C#': '#239120',
    PHP: '#4F5D95',
    Ruby: '#701516',
    Go: '#00ADD8',
    Rust: '#dea584',
    Swift: '#ffac45',
    Kotlin: '#F18E33',
    Dart: '#00B4AB',
    HTML: '#e34c26',
    CSS: '#1572B6',
    Vue: '#2c3e50',
    React: '#61DAFB',
  };
  return colors[language] || '#8b949e';
};

export default PostNew;

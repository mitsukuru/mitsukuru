import PropTypes from 'prop-types';
import { PRODUCT_TYPES } from '@/constants/productTypes';
import styles from './ProductFields.module.scss';

// プロダクトの種類と、診断に使うURL（App Store／Webサービス）の入力欄
const ProductFields = ({ productType, appStoreUrl = '', webUrl = '', onChange }) => (
  <div className={styles.wrapper}>
    <span className={styles.label}>プロダクトの種類</span>
    <div className={styles.typeOptions} role="radiogroup" aria-label="プロダクトの種類">
      {PRODUCT_TYPES.map(({ value, label, icon: Icon }) => (
        <label
          key={value}
          className={`${styles.typeOption} ${productType === value ? styles.typeOptionSelected : ''}`}
        >
          <input
            type="radio"
            name="product_type"
            value={value}
            checked={productType === value}
            onChange={(e) => onChange('product_type', e.target.value)}
            className={styles.radio}
          />
          <Icon size={16} />
          {label}
        </label>
      ))}
    </div>

    {productType === 'ios_app' && (
      <div className={styles.urlField}>
        <label htmlFor="app_store_url" className={styles.label}>App StoreのURL</label>
        <input
          type="url"
          id="app_store_url"
          name="app_store_url"
          value={appStoreUrl}
          onChange={(e) => onChange('app_store_url', e.target.value)}
          required
          placeholder="https://apps.apple.com/jp/app/アプリ名/id1234567890"
          className={styles.input}
        />
        <p className={styles.hint}>App Storeのアプリページを開き、共有ボタンから「リンクをコピー」したURLを貼ってください。</p>
      </div>
    )}

    {productType === 'web_service' && (
      <div className={styles.urlField}>
        <label htmlFor="web_url" className={styles.label}>WebサービスのURL</label>
        <input
          type="url"
          id="web_url"
          name="web_url"
          value={webUrl}
          onChange={(e) => onChange('web_url', e.target.value)}
          required
          placeholder="https://example.com"
          className={styles.input}
        />
        <p className={styles.hint}>トップページやLPなど、初めての人が最初に見るページのURLを入れてください。</p>
      </div>
    )}
  </div>
);

ProductFields.propTypes = {
  productType: PropTypes.string.isRequired,
  appStoreUrl: PropTypes.string,
  webUrl: PropTypes.string,
  onChange: PropTypes.func.isRequired,
};

export default ProductFields;

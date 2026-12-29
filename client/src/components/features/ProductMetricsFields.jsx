import PropTypes from 'prop-types';
import styles from './ProductMetricsFields.module.scss';

// 今月の売上・ユーザー数（本人が入力する）と、売上を公開するかどうか
const ProductMetricsFields = ({ revenue = '', usersCount = '', revenuePublic = true, onChange }) => (
  <fieldset className={styles.wrapper}>
    <legend className={styles.legend}>今月の数字（任意）</legend>
    <p className={styles.hint}>ホームのカードに表示されます。あとから変えることもできます。</p>
    <div className={styles.row}>
      <label className={styles.field}>
        <span className={styles.label}>月の売上（円）</span>
        <input
          type="text"
          inputMode="numeric"
          name="metrics_revenue"
          value={revenue}
          onChange={(e) => onChange('revenue', e.target.value)}
          placeholder="例：48000"
          className={styles.input}
          autoComplete="off"
        />
      </label>
      <label className={styles.field}>
        <span className={styles.label}>ユーザー数（人）</span>
        <input
          type="text"
          inputMode="numeric"
          name="metrics_users_count"
          value={usersCount}
          onChange={(e) => onChange('users_count', e.target.value)}
          placeholder="例：2100"
          className={styles.input}
          autoComplete="off"
        />
      </label>
    </div>
    <label className={styles.checkbox}>
      <input
        type="checkbox"
        checked={revenuePublic}
        onChange={(e) => onChange('revenue_public', e.target.checked)}
      />
      売上をほかの人にも見せる
    </label>
    <p className={styles.hint}>オフにすると、ほかの人には「非公開」と表示されます。</p>
  </fieldset>
);

ProductMetricsFields.propTypes = {
  revenue: PropTypes.oneOfType([PropTypes.string, PropTypes.number]),
  usersCount: PropTypes.oneOfType([PropTypes.string, PropTypes.number]),
  revenuePublic: PropTypes.bool,
  onChange: PropTypes.func.isRequired,
};

export default ProductMetricsFields;

import PropTypes from 'prop-types';
import { ExternalLink, Sparkles, ListChecks, BarChart3, MessageSquareWarning, Info } from 'lucide-react';
import styles from './DiagnosisReport.module.scss';

const SEVERITY_LABELS = { high: '優先度 高', medium: '優先度 中', low: '優先度 低' };
const CATEGORY_LABELS = { marketing: '売り方', technical: '技術', user_voice: 'ユーザーの声' };

const scoreTone = (score) => {
  if (score >= 80) return styles.good;
  if (score >= 50) return styles.fair;
  return styles.poor;
};

// 比較の1行：中央値より良いか悪いかを言葉でも示す
const comparisonText = (item) => {
  const mine = Number(item.mine);
  const median = Number(item.median);
  if (mine === median) return '中央値と同じ';
  const better = item.higher_is_better ? mine > median : mine < median;
  return better ? '中央値より良い' : '中央値より見劣り';
};

const DiagnosisReport = ({ diagnosis }) => {
  const result = diagnosis.result || {};
  const findings = result.findings || [];
  const findingById = Object.fromEntries(findings.map((f) => [f.id, f]));
  const subject = result.subject || {};
  const benchmark = result.benchmark || {};

  return (
    <div className={styles.report}>
      <header className={styles.subject}>
        <span className={styles.kindBadge}>{diagnosis.target_kind === 'ios_app' ? 'iOSアプリ' : 'Webサービス'}</span>
        <h1 className={styles.subjectName}>{subject.name || diagnosis.target_url}</h1>
        <div className={styles.subjectMeta}>
          {subject.genre && <span>ジャンル：{subject.genre}</span>}
          {subject.version && <span>バージョン：{subject.version}</span>}
          {diagnosis.completed_at && (
            <span>診断日：{new Date(diagnosis.completed_at).toLocaleDateString('ja-JP')}</span>
          )}
          <a href={subject.url || diagnosis.target_url} target="_blank" rel="noopener noreferrer">
            ページを開く <ExternalLink size={12} />
          </a>
        </div>
      </header>

      {result.summary && <p className={styles.summary}>{result.summary}</p>}

      <section className={styles.section} aria-labelledby="scores-heading">
        <h2 id="scores-heading" className={styles.sectionTitle}>観点ごとの評価</h2>
        <div className={styles.scores}>
          {(result.scores || []).map((s) => (
            <div key={s.key} className={styles.scoreCard}>
              <div className={styles.scoreHead}>
                <span>{s.label}</span>
                <strong className={scoreTone(s.score)}>{s.score}<small>/100</small></strong>
              </div>
              <div className={styles.scoreBar} aria-hidden="true">
                <div className={`${styles.scoreFill} ${scoreTone(s.score)}`} style={{ width: `${s.score}%` }} />
              </div>
              <p className={styles.scoreComment}>
                {result.category_comments?.[s.key] || (s.finding_count === 0 ? '気になる点は見つかりませんでした' : `気になる点：${s.finding_count}件`)}
              </p>
            </div>
          ))}
        </div>
      </section>

      <section className={styles.section} aria-labelledby="top-heading">
        <h2 id="top-heading" className={styles.sectionTitle}>
          <Sparkles size={18} /> 今いちばん効く改善
        </h2>
        {(result.top_improvements || []).length === 0 ? (
          <p className={styles.muted}>公開データから見る限り、大きな問題は見つかりませんでした。</p>
        ) : (
          <ol className={styles.topList}>
            {result.top_improvements.map((item, index) => (
              <li key={`${item.title}-${index}`} className={styles.topItem}>
                <span className={styles.topRank}>{index + 1}</span>
                <div className={styles.topBody}>
                  <h3>{item.title}</h3>
                  <p><strong>なぜ：</strong>{item.reason}</p>
                  <p><strong>どうやって：</strong>{item.how}</p>
                  <ul className={styles.evidenceList} aria-label="根拠">
                    {(item.finding_ids || []).map((id) => findingById[id] && (
                      <li key={id} className={styles.evidence}>根拠：{findingById[id].evidence}</li>
                    ))}
                  </ul>
                </div>
              </li>
            ))}
          </ol>
        )}
      </section>

      <section className={styles.section} aria-labelledby="benchmark-heading">
        <h2 id="benchmark-heading" className={styles.sectionTitle}>
          <BarChart3 size={18} /> 同じジャンルのアプリとの比較
        </h2>
        {benchmark.available ? (
          <>
            <p className={styles.muted}>
              {benchmark.scope === 'same_genre_and_scale' ? '同じジャンル・同じくらいの規模' : '同じジャンル'}
              （{benchmark.genre}）の{benchmark.peer_count}件と比べています。
            </p>
            <table className={styles.table}>
              <thead>
                <tr><th scope="col">項目</th><th scope="col">このプロダクト</th><th scope="col">中央値</th><th scope="col">比べると</th></tr>
              </thead>
              <tbody>
                {benchmark.items.map((item) => (
                  <tr key={item.key}>
                    <th scope="row">{item.label}</th>
                    <td>{item.mine}{item.unit}</td>
                    <td>{item.median}{item.unit}</td>
                    <td>{comparisonText(item)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </>
        ) : (
          <p className={styles.muted}>{benchmark.message || '比較データを集めています。'}</p>
        )}
      </section>

      {(result.review_topics || []).length > 0 && (
        <section className={styles.section} aria-labelledby="reviews-heading">
          <h2 id="reviews-heading" className={styles.sectionTitle}>
            <MessageSquareWarning size={18} /> 直近の低評価レビューで多い不満
          </h2>
          <ul className={styles.topicList}>
            {result.review_topics.map((topic) => (
              <li key={topic.key}>
                <div className={styles.topicHead}>
                  <span>{topic.label}</span>
                  <span className={styles.topicCount}>{topic.count}件</span>
                </div>
                {topic.examples?.map((ex, i) => <p key={i} className={styles.quote}>「{ex}」</p>)}
              </li>
            ))}
          </ul>
        </section>
      )}

      <section className={styles.section} aria-labelledby="findings-heading">
        <h2 id="findings-heading" className={styles.sectionTitle}>
          <ListChecks size={18} /> 見つかった点（{findings.length}件）
        </h2>
        {findings.map((f) => (
          <details key={f.id} className={styles.finding}>
            <summary>
              <span className={`${styles.severity} ${styles[f.severity]}`}>{SEVERITY_LABELS[f.severity]}</span>
              <span className={styles.findingCategory}>{CATEGORY_LABELS[f.category]}</span>
              {f.title}
            </summary>
            <p>{f.detail}</p>
            <p><strong>根拠：</strong>{f.evidence}</p>
            <p><strong>対策：</strong>{f.suggestion}</p>
          </details>
        ))}
      </section>

      <footer className={styles.notes}>
        <Info size={14} />
        <div>
          {(result.data_notes || []).map((note) => <p key={note}>{note}</p>)}
          <p>{diagnosis.ai_used ? '改善トップ3と講評はAIが所見をもとに作成しています。' : 'この結果はルールによる判定だけで作成しています（AIは使っていません）。'}</p>
        </div>
      </footer>
    </div>
  );
};

DiagnosisReport.propTypes = {
  diagnosis: PropTypes.shape({
    target_kind: PropTypes.string.isRequired,
    target_url: PropTypes.string.isRequired,
    completed_at: PropTypes.string,
    ai_used: PropTypes.bool,
    result: PropTypes.object,
  }).isRequired,
};

export default DiagnosisReport;

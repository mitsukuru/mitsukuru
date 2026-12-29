import axios from '@/utils/axiosConfig';
import API_CONFIG from '@/config/api';

const BASE = `${API_CONFIG.baseURL}/api/v1`;

// サーバーのエラーメッセージをそのまま見せる
const toError = (error) => {
  const message = error.response?.data?.error;
  return new Error(message || '通信に失敗しました。時間をおいてもう一度お試しください。');
};

// URL か 自分の投稿ID を指定して診断を依頼する
export const createDiagnosis = async ({ url, postId }) => {
  try {
    const body = postId ? { post_id: postId } : { url };
    const res = await axios.post(`${BASE}/diagnoses`, body);
    return res.data.diagnosis;
  } catch (error) {
    throw toError(error);
  }
};

export const fetchDiagnosis = async (token) => {
  try {
    const res = await axios.get(`${BASE}/diagnoses/${encodeURIComponent(token)}`);
    return res.data.diagnosis;
  } catch (error) {
    throw toError(error);
  }
};

export const fetchLatestDiagnosis = async (postId) => {
  try {
    const res = await axios.get(`${BASE}/posts/${postId}/diagnoses/latest`);
    return res.data.diagnosis;
  } catch (error) {
    throw toError(error);
  }
};

// 公開設定を変える（本人だけ）。visibility は "public" か "private"
export const updateDiagnosisVisibility = async (token, visibility) => {
  try {
    const res = await axios.patch(`${BASE}/diagnoses/${encodeURIComponent(token)}`, { visibility });
    return res.data.diagnosis;
  } catch (error) {
    throw toError(error);
  }
};

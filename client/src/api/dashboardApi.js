import axios from '@/utils/axiosConfig';
import API_CONFIG from '@/config/api';

// ログインしている本人のダッシュボード
export const fetchDashboard = async () => {
  try {
    const res = await axios.get(`${API_CONFIG.baseURL}/api/v1/dashboard`);
    return res.data;
  } catch (error) {
    const message = error.response?.data?.message || error.response?.data?.error;
    throw new Error(message || 'ダッシュボードを読み込めませんでした。時間をおいてもう一度お試しください。');
  }
};

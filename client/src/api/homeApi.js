import axios from '@/utils/axiosConfig';
import API_CONFIG from '@/config/api';

const BASE = `${API_CONFIG.baseURL}/api/v1`;

const toError = (error) => {
  const message = error.response?.data?.message || error.response?.data?.error;
  return new Error(message || '読み込みに失敗しました。時間をおいてもう一度お試しください。');
};

// ホームの「プロダクト」タブ
export const fetchHomeProducts = async () => {
  try {
    const res = await axios.get(`${BASE}/home/products`);
    return res.data.products || [];
  } catch (error) {
    throw toError(error);
  }
};

// ホームの「相談」タブ（回答待ちの件数つき）
export const fetchConsultations = async () => {
  try {
    const res = await axios.get(`${BASE}/consultations`);
    return { consultations: res.data.consultations || [], waitingCount: res.data.waiting_count || 0 };
  } catch (error) {
    throw toError(error);
  }
};

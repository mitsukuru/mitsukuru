import axios from "@/utils/axiosConfig";
import API_CONFIG from "@/config/api";
import { handleApiError } from "@/utils/apiErrorHandler";

export const fetchComments = async (postId) => {
  try {
    const res = await axios.get(`${API_CONFIG.baseURL}/api/v1/posts/${postId}/comments`);
    return res.data;
  } catch (error) {
    handleApiError(error, 'fetchComments');
    throw error;
  }
};

export const createComment = async (postId, commentData) => {
  try {
    // 認証は axiosConfig が付ける Authorization ヘッダーで行う
    const res = await axios.post(`${API_CONFIG.baseURL}/api/v1/posts/${postId}/comments`, {
      comment: commentData
    });
    return res.data;
  } catch (error) {
    handleApiError(error, 'createComment');
    throw error;
  }
};

export const deleteComment = async (postId, commentId) => {
  try {
    const res = await axios.delete(`${API_CONFIG.baseURL}/api/v1/posts/${postId}/comments/${commentId}`);
    return res.data;
  } catch (error) {
    handleApiError(error, 'deleteComment');
    throw error;
  }
};
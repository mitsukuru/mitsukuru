import { Smartphone, Globe, Box } from 'lucide-react';

// プロダクトの種類（サーバー側の Post::PRODUCT_TYPES と揃える）
export const PRODUCT_TYPES = [
  { value: 'ios_app', label: 'iOSアプリ', icon: Smartphone },
  { value: 'web_service', label: 'Webサービス', icon: Globe },
  { value: 'other', label: 'その他', icon: Box },
];

import { buildApiUrl } from './api-url';
import { emitDesktopBackendUnavailable } from './api-errors';

const API_BASE =
  import.meta.env.MODE === 'desktop'
    ? import.meta.env.VITE_DESKTOP_API_BASE_URL || '/api'
    : (import.meta.env.VITE_API_BASE_URL || 'http://localhost:8080').replace(/\/$/, '');

export const currentApiBase = API_BASE;
export const apiUrl = (path) => buildApiUrl(API_BASE, path);

export async function request(url, options) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 15000);
  const cancel = () => controller.abort();
  options?.signal?.addEventListener('abort', cancel, { once: true });
  if (options?.signal?.aborted) controller.abort();
  try {
    return await fetch(url, { ...options, signal: controller.signal });
  } catch (cause) {
    if (options?.signal?.aborted) throw cause;
    const error = new Error(
      controller.signal.aborted
        ? 'Máy chủ phản hồi quá lâu. Vui lòng thử lại.'
        : 'Không kết nối được máy chủ. Kiểm tra kết nối và thử lại.',
    );
    error.code = controller.signal.aborted ? 'REQUEST_TIMEOUT' : 'NETWORK_ERROR';
    throw error;
  } finally {
    clearTimeout(timer);
    options?.signal?.removeEventListener('abort', cancel);
  }
}

export async function parseResponse(response) {
  if (response.ok) return response.status === 204 ? null : response.json();
  const data = await response.json().catch(() => ({}));
  emitDesktopBackendUnavailable(data.code, import.meta.env.MODE);
  const error = new Error(data.message || `Yêu cầu thất bại (${response.status})`);
  error.code = data.code;
  error.status = response.status;
  error.fields = data.fields;
  throw error;
}

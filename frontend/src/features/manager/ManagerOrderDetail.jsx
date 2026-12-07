import React, { useEffect, useId, useState } from 'react';
import { adminApi } from '../../api/manager-api';
import { useManagerReadPause } from '../../shared/hooks/useManagerResource';
import {
  showReturn,
  displayOrderLabel,
  deliveryLabel,
  returnLabels,
} from '../../shared/utils/order-display';
import '../../shared/styles/order-display.css';
const OrderPaymentPanel = React.lazy(() => import('./ManagerPaymentPanel'));
export { returnLabels } from '../../shared/utils/order-display';
import { User, Calendar, CreditCard, MapPin, RotateCcw, AlertTriangle, X } from 'lucide-react';
import { ManagerDialog } from './ManagerKit';

export const orderLabels = {
  PENDING: 'Chờ xác nhận',
  PENDING_PAYMENT: 'Chờ thanh toán',
  CONFIRMED: 'Đã xác nhận',
  PREPARING: 'Đang chuẩn bị',
  SHIPPED: 'Đang giao',
  DELIVERING: 'Đang giao',
  DELIVERED: 'Đã giao — chờ khách xác nhận',
  COMPLETED: 'Khách đã nhận hàng',
  CANCELLED: 'Đã hủy',
};
export const paymentLabels = {
  PENDING: 'Chờ thanh toán',
  PAID: 'Đã thanh toán',
  COD: 'Thanh toán khi nhận hàng',
  EXPIRED: 'Hết hạn',
  CANCELLED: 'Đã hủy',
  FAILED: 'Thanh toán thất bại',
};
export const money = (value) =>
  new Intl.NumberFormat('vi-VN', {
    style: 'currency',
    currency: 'VND',
    maximumFractionDigits: 0,
  }).format(Number(value || 0));
export const date = (value) => (value ? new Date(value).toLocaleString('vi-VN') : '—');

export default function ManagerOrderDetail({
  detail: sourceDetail,
  loading,
  error,
  onRetry,
  onClose,
  onCancel,
  inline = false,
}) {
  const titleId = useId();
  const [processed, setProcessed] = useState(null);
  const [action, setAction] = useState('');
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false);
  const [financeEditing, setFinanceEditing] = useState(false);
  const [failure, setFailure] = useState('');
  const detail = processed || sourceDetail;
  useManagerReadPause(!!action);
  useEffect(() => {
    setProcessed(null);
  }, [sourceDetail]);
  const actionLabels = {
    APPROVED: 'Chấp thuận đổi trả',
    REJECTED: 'Từ chối đổi trả',
    COMPLETED: 'Hoàn tất đổi trả',
  };
  const openAction = (value) => {
    setAction(value);
    setNote('');
    setFailure('');
  };
  const close = () => {
    if (busy || financeEditing) return;
    if (action) {
      setAction('');
      setFailure('');
    } else onClose();
  };
  const process = async (event) => {
    event.preventDefault();
    if (busy) return;
    if (action !== 'APPROVED' && !note.trim()) {
      setFailure('Vui lòng nhập lý do hoặc ghi chú xử lý.');
      return;
    }
    setBusy(true);
    setFailure('');
    try {
      const updated = await adminApi(`/api/manager/orders/${detail.id}/return`, {
        method: 'PATCH',
        body: { status: action, note: note.trim() },
      });
      setProcessed(updated);
      setAction('');
    } catch (error) {
      setFailure(
        error.status === 404 && /No static resource.*\/return/i.test(error.message)
          ? 'Backend đang chạy phiên bản chưa có chức năng xử lý đổi trả. Cần khởi động lại backend bản mới; chạy migration thôi chưa đủ. Ghi chú của bạn vẫn được giữ để thử lại.'
          : error.message,
      );
    } finally {
      setBusy(false);
    }
  };
  const current = detail || {};
  const title = `Đơn hàng #${current.orderCode || current.id || ''}`;
  const content = (
    <>
      {loading ? (
        <p role="status">Đang tải chi tiết...</p>
      ) : error ? (
        <div role="alert">
          <p>{error}</p>
          <button onClick={onRetry}>Thử lại</button>
        </div>
      ) : detail ? (
        <>
          <span
            className={`admin-status admin-status-${showReturn(detail) ? 'return-requested' : (detail.status || '').toLowerCase()}`}
          >
            <span className="admin-badge-dot" />
            {displayOrderLabel(detail, orderLabels)}
          </span>
          <h3>Sản phẩm</h3>
          <div className="admin-detail-items">
            {(detail.items || []).map((item) => (
              <div key={item.id} className="admin-detail-item-card">
                <div className="admin-detail-item-main">
                  <span className="admin-detail-item-name">
                    {item.product?.name || 'Sản phẩm'} × {item.quantity}
                  </span>
                  {(item.size || item.color) && (
                    <small className="admin-detail-item-variant">
                      {[item.size, item.color].filter(Boolean).join(' / ')}
                    </small>
                  )}
                </div>
                <b className="admin-detail-item-price">
                  {money(Number(item.unitPrice || 0) * item.quantity)}
                </b>
              </div>
            ))}
          </div>
          <div className="admin-detail-total">
            <span>Phí giao hàng</span>
            <strong>
              {Number(detail.shippingFee || 0) > 0 ? money(detail.shippingFee) : 'Miễn phí'}
            </strong>
          </div>
          <div className="admin-detail-total">
            <span>Tổng tiền</span>
            <strong>{money(detail.totalAmount)}</strong>
          </div>
          <h3>Thông tin khách hàng và đơn hàng</h3>
          <div className="admin-detail-grid">
            {showReturn(detail) && (
              <div>
                <span>Trạng thái giao hàng</span>
                <b>{deliveryLabel(detail, orderLabels)}</b>
              </div>
            )}
            <div>
              <span>
                <User size={12} className="manager-inline-icon" />
                Khách hàng
              </span>
              <b>{detail.customer?.fullName || '—'}</b>
              <small>{detail.customer?.email || ''}</small>
            </div>
            <div>
              <span>
                <Calendar size={12} className="manager-inline-icon" />
                Ngày đặt
              </span>
              <b>{date(detail.createdAt)}</b>
            </div>
            <div>
              <span>
                <CreditCard size={12} className="manager-inline-icon" />
                Phương thức thanh toán
              </span>
              <b>
                {detail.paymentMethod === 'COD'
                  ? 'Thanh toán khi nhận hàng'
                  : detail.paymentMethod === 'PAYOS'
                    ? 'PayOS / VietQR'
                    : detail.paymentMethod || '—'}
              </b>
            </div>
            <div>
              <span>Trạng thái thanh toán</span>
              <b>{paymentLabels[detail.paymentStatus] || detail.paymentStatus || '—'}</b>
            </div>
            <div className="admin-detail-wide">
              <span>
                <MapPin size={12} className="manager-inline-icon" />
                Địa chỉ giao hàng
              </span>
              <b>{detail.deliveryAddress || '—'}</b>
            </div>
            <div>
              <span>
                <RotateCcw size={12} className="manager-inline-icon" />
                Đổi trả
              </span>
              <b>{returnLabels[detail.returnStatus || 'NONE'] || detail.returnStatus}</b>
              {detail.returnReason && <small>{detail.returnReason}</small>}
            </div>
            {detail.status === 'CANCELLED' && (
              <div className="admin-detail-wide manager-detail-cancel">
                <span>
                  <AlertTriangle size={12} className="manager-inline-icon" />
                  Lý do hủy đơn
                </span>
                <b className="manager-cancel-reason">
                  {detail.cancelReason?.trim() || 'Chưa có lý do hủy'}
                </b>
                {!detail.cancelReason?.trim() && onCancel && (
                  <button className="admin-action" onClick={() => onCancel(detail)}>
                    Bổ sung lý do
                  </button>
                )}
              </div>
            )}
          </div>
          {detail.finance && (
            <React.Suspense fallback={<p role="status">Đang tải thông tin thanh toán…</p>}>
              <OrderPaymentPanel
                key={detail.id}
                order={detail}
                onUpdated={setProcessed}
                onEditingChange={setFinanceEditing}
              />
            </React.Suspense>
          )}
          {showReturn(detail) && (
            <section className="admin-return-management" aria-label="Xử lý đổi trả">
              <h3>Theo dõi đổi trả</h3>
              <p>Yêu cầu lúc: {date(detail.returnRequestedAt)}</p>
              <p>Ghi nhận kết quả đổi trả. Hệ thống không tự thay đổi tồn kho hoặc lượt voucher.</p>
              <ol className="return-history">
                {(detail.returnHistory || []).map((entry, index) => (
                  <li key={entry.id || index}>
                    <b>{returnLabels[entry.status] || entry.status}</b>
                    <small>
                      {date(entry.createdAt)}
                      {entry.managerName ? ` · ${entry.managerName}` : ''}
                    </small>
                    <p>{entry.note || 'Không có ghi chú'}</p>
                  </li>
                ))}
              </ol>
              {!detail.returnHistory?.length && <p>Chưa có lịch sử xử lý.</p>}
              {!action && (
                <div className="admin-dialog-actions">
                  {detail.returnStatus === 'REQUESTED' && (
                    <>
                      <button className="admin-primary" onClick={() => openAction('APPROVED')}>
                        Chấp thuận
                      </button>
                      <button
                        className="admin-action danger-text"
                        onClick={() => openAction('REJECTED')}
                      >
                        Từ chối
                      </button>
                    </>
                  )}
                  {detail.returnStatus === 'APPROVED' && (
                    <button className="admin-primary" onClick={() => openAction('COMPLETED')}>
                      Hoàn tất xử lý
                    </button>
                  )}
                </div>
              )}
              {action && (
                <form onSubmit={process} className="admin-return-form">
                  <h4>{actionLabels[action]}</h4>
                  <label htmlFor="return-processing-note">
                    {action === 'REJECTED'
                      ? 'Lý do từ chối'
                      : action === 'COMPLETED'
                        ? 'Ghi chú cách xử lý đổi trả'
                        : 'Ghi chú (không bắt buộc)'}
                  </label>
                  <textarea
                    id="return-processing-note"
                    autoFocus
                    required={action !== 'APPROVED'}
                    maxLength={1000}
                    value={note}
                    disabled={busy}
                    onChange={(e) => setNote(e.target.value)}
                  />
                  <small>{note.length}/1.000 ký tự · Nội dung được thông báo cho khách.</small>
                  {failure && (
                    <p role="alert" className="danger-text">
                      {failure}
                    </p>
                  )}
                  <div className="admin-dialog-actions">
                    <button type="button" disabled={busy} onClick={close}>
                      Quay lại
                    </button>
                    <button
                      className="admin-primary"
                      disabled={busy || (action !== 'APPROVED' && !note.trim())}
                    >
                      {busy ? 'Đang lưu...' : 'Xác nhận xử lý'}
                    </button>
                  </div>
                </form>
              )}
            </section>
          )}
        </>
      ) : null}
    </>
  );
  if (!inline)
    return (
      <ManagerDialog open onClose={close} size="lg" closeLabel="Đóng chi tiết" title={title}>
        {content}
      </ManagerDialog>
    );

  return (
    <aside
      className="order-detail-panel"
      aria-labelledby={titleId}
      onKeyDown={(event) => {
        if (event.key === 'Escape' && !event.defaultPrevented) {
          event.stopPropagation();
          close();
        }
      }}
    >
      <div className="order-detail-head">
        <h2 id={titleId}>{title}</h2>
        <button
          type="button"
          autoFocus
          className="manager-icon-btn"
          aria-label="Đóng chi tiết"
          onClick={close}
          disabled={busy || financeEditing}
        >
          <X size={18} />
        </button>
      </div>
      {content}
    </aside>
  );
}

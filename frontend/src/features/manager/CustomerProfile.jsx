import React, { useCallback, useRef, useState } from 'react';
import { displayOrderLabel } from '../../shared/utils/order-display';
import { adminApi, adminEndpoints } from '../../api/manager-api';
import { useManagerResource } from '../../shared/hooks/useManagerResource';
import ManagerOrderDetail, {
  money,
  date,
  orderLabels,
  paymentLabels,
  returnLabels,
} from './ManagerOrderDetail';
import CustomerLifecycle, { lifecycleExplanation } from './CustomerLifecycle';

const tabs = [
  ['orders', 'Đơn hàng'],
  ['activities', 'Lịch sử hoạt động'],
  ['addresses', 'Địa chỉ'],
  ['feedback', 'Đánh giá'],
  ['surveys', 'Khảo sát'],
  ['vouchers', 'Voucher'],
];
const voucherLabels = {
  AVAILABLE: 'Còn sử dụng',
  USED: 'Đã dùng',
  EXPIRED: 'Hết hạn',
  DISABLED: 'Đã tắt',
  UPCOMING: 'Chưa đến hạn',
};
const feedbackLabels = { NEW: 'Mới', IN_PROGRESS: 'Đang xử lý', RESOLVED: 'Đã xử lý' };
const releaseLabels = {
  UNKNOWN: 'Chưa có dữ liệu hoàn lượt',
  RELEASED: 'Đã hoàn lượt',
  COUNTED: 'Đang tính lượt',
};
const text = (value) => (value == null || value === '' ? 'Chưa khai báo' : value);
function ErrorBox({ message, retry }) {
  return (
    <div className="admin-list-error" role="alert">
      <p>{message}</p>
      <button className="admin-action" onClick={retry}>
        Thử lại
      </button>
    </div>
  );
}
function useProfileData(url, enabled = true) {
  const fetcher = useCallback((signal) => adminApi(url, { signal }), [url]);
  return useManagerResource(fetcher, { enabled });
}

function ProfileOrderDetail({ orderId, onClose }) {
  const { data, loading, error, load } = useProfileData(adminEndpoints.order(orderId));

  return (
    <ManagerOrderDetail
      inline
      detail={data || { id: orderId }}
      loading={loading && !data}
      error={error}
      onRetry={() => load()}
      onClose={onClose}
    />
  );
}

export default function CustomerProfile({ customerId, location, go }) {
  const validId = /^[1-9][0-9]*$/.test(customerId);
  const base = `/api/manager/users/${customerId}/profile`;
  const resource = useProfileData(base, validId);
  const params = new URLSearchParams(location.split('?')[1]);
  const tab = tabs.some(([key]) => key === params.get('tab')) ? params.get('tab') : 'orders';
  const page = Math.max(0, Number.parseInt(params.get('historyPage'), 10) || 0);
  const [selectedOrder, setSelectedOrder] = useState(null);
  const detailOpener = useRef(null);
  const detailId = selectedOrder?.location === location ? selectedOrder.id : null;
  const openDetail = (orderId, event) => {
    detailOpener.current = event.currentTarget;
    setSelectedOrder({ id: orderId, location });
  };
  const closeDetail = () => {
    setSelectedOrder(null);
    detailOpener.current?.focus();
    detailOpener.current = null;
  };
  const navigate = (nextTab, nextPage = 0) => {
    setSelectedOrder(null);
    const next = new URLSearchParams(params);
    next.set('tab', nextTab);
    next.set('historyPage', String(nextPage));
    go(`users/${customerId}?${next}`);
  };
  const back = () => {
    const next = new URLSearchParams(params);
    next.delete('tab');
    next.delete('historyPage');
    if (!next.has('q')) next.set('q', '');
    if (!next.has('page')) next.set('page', '0');
    go(`users?${next}`);
  };
  const { data, error, loading, load } = resource;
  const customer = data?.customer,
    summary = data?.summary;
  return (
    <section className="customer-profile">
      <button className="admin-action" onClick={back}>
        ← Danh sách khách hàng
      </button>
      {!validId ? (
        <p role="alert">Không tìm thấy khách hàng.</p>
      ) : loading && !data ? (
        <p role="status">Đang tải hồ sơ...</p>
      ) : error && !data ? (
        <ErrorBox message={error} retry={() => load()} />
      ) : (
        customer && (
          <>
            <div className="admin-panel profile-identity">
              <div>
                <h2>{customer.fullName}</h2>
                <span className="admin-status">
                  {customer.locked ? 'Đã khóa' : 'Đang hoạt động'}
                </span>
              </div>
              <CustomerLifecycle segment={data.segmentation} />
              {data.segmentation && <p className="profile-explanation">{lifecycleExplanation}</p>}
              <dl className="profile-fields">
                <div>
                  <dt>Email</dt>
                  <dd>{text(customer.email)}</dd>
                </div>
                <div>
                  <dt>Điện thoại</dt>
                  <dd>{text(customer.phone)}</dd>
                </div>
                <div>
                  <dt>Tuổi</dt>
                  <dd>{text(customer.age)}</dd>
                </div>
                <div>
                  <dt>Ngày đăng ký</dt>
                  <dd>{date(customer.createdAt)}</dd>
                </div>
                <div className="profile-wide">
                  <dt>Sở thích</dt>
                  <dd>{text(customer.preferences)}</dd>
                </div>
                {customer.locked && (
                  <div className="profile-wide">
                    <dt>Lý do khóa</dt>
                    <dd>{text(customer.lockReason)}</dd>
                  </div>
                )}
              </dl>
            </div>
            <div className="profile-metrics">
              {[
                ['Tổng đơn', summary.totalOrders],
                ['Đơn hoàn thành', summary.completedOrders],
                ['Đơn hủy', summary.cancelledOrders],
                ['Đơn có yêu cầu đổi trả', summary.returnOrders],
                ['Giá trị đơn hoàn thành', money(summary.completedValue)],
                ['Ngày đặt gần nhất (đơn hoàn thành)', date(summary.lastCompletedOrderAt)],
              ].map(([label, value]) => (
                <div className="admin-panel" key={label}>
                  <span>{label}</span>
                  <strong>{value}</strong>
                </div>
              ))}
            </div>
            <p className="profile-explanation">
              Giá trị đơn hoàn thành là tổng tiền sau giảm giá của đơn COMPLETED; bao gồm đơn có yêu
              cầu đổi trả. Đây không phải số tiền đã thu.
            </p>
            <div className="admin-panel">
              <nav className="profile-tabs" aria-label="Nội dung hồ sơ">
                {tabs.map(([key, label]) => (
                  <button
                    key={key}
                    className={tab === key ? 'admin-primary' : 'admin-action'}
                    aria-current={tab === key ? 'page' : undefined}
                    onClick={() => navigate(key)}
                  >
                    {label}
                  </button>
                ))}
              </nav>
              <div className={`order-layout${detailId ? ' has-detail' : ''}`}>
                <div className="order-list">
                  {tab === 'vouchers' ? (
                    <div className="profile-voucher-sections">
                      <ProfileList
                        key="issued"
                        base={base}
                        kind="vouchers"
                        title="Voucher được cấp"
                      />
                      <ProfileList
                        key="usage"
                        base={base}
                        kind="voucher-usages"
                        title="Lịch sử sử dụng"
                        detailId={detailId}
                        onDetail={openDetail}
                      />
                    </div>
                  ) : (
                    <ProfileList
                      key={tab}
                      base={base}
                      kind={tab}
                      title={tabs.find(([key]) => key === tab)[1]}
                      controlledPage={page}
                      onPage={(next) => navigate(tab, next)}
                      detailId={detailId}
                      onDetail={openDetail}
                    />
                  )}
                </div>
                {detailId && (
                  <ProfileOrderDetail key={detailId} orderId={detailId} onClose={closeDetail} />
                )}
              </div>
            </div>
          </>
        )
      )}
    </section>
  );
}

function OrderDetailButton({ orderId, detailId, onDetail }) {
  return (
    <button
      type="button"
      className="admin-action"
      aria-expanded={detailId === orderId}
      onClick={(event) => onDetail(orderId, event)}
    >
      Chi tiết đơn
    </button>
  );
}

function ActivityRecord({ row, detailId, onDetail }) {
  const types = {
    ORDER: 'Đơn hàng',
    FEEDBACK: 'Đánh giá',
    SURVEY: 'Khảo sát',
    SUPPORT_TICKET: 'Phiếu hỗ trợ',
    CARE_TASK: 'Công việc chăm sóc',
  };
  const actions = {
    CREATED: 'Đã tạo',
    SUBMITTED: 'Đã hoàn thành khảo sát',
    COMPLETED: 'Đã hoàn thành',
    UPDATE: 'Đã cập nhật',
    ORDER_STATUS: 'Đổi trạng thái đơn',
    RETURN_PROCESS: 'Xử lý đổi trả',
    DELETE: 'Đã xóa',
    HIDE: 'Đã ẩn',
    SHOW: 'Đã hiện',
    CUSTOMER_CANCEL: 'Khách hàng đã hủy đơn',
    CUSTOMER_RECEIPT: 'Khách hàng đã xác nhận nhận hàng',
  };
  return (
    <>
      <h3>
        {types[row.type] || 'Hoạt động'} #{row.targetId}
      </h3>
      <p>
        {actions[row.action] || 'Đã cập nhật'} ·{' '}
        <time dateTime={row.createdAt}>{date(row.createdAt)}</time>
      </p>
      {row.type === 'ORDER' && (
        <OrderDetailButton orderId={row.targetId} detailId={detailId} onDetail={onDetail} />
      )}
    </>
  );
}
function ProfileList({ base, kind, title, controlledPage, onPage, detailId, onDetail }) {
  const [localPage, setLocalPage] = useState(0);
  const page = controlledPage ?? localPage;
  const setPage = onPage || setLocalPage;
  const { data, loading, error, load } = useProfileData(`${base}/${kind}?page=${page}&size=10`);
  return (
    <section className="profile-history" aria-label={title}>
      <h2>{title}</h2>
      {loading && !data ? (
        <p role="status">Đang tải {title.toLowerCase()}...</p>
      ) : error && !data ? (
        <ErrorBox message={error} retry={() => load()} />
      ) : (
        data && (
          <>
            <p>{data.totalElements} bản ghi</p>
            {kind === 'activities' && (
              <p>
                Chỉ hiển thị sự kiện đã lưu; không suy đoán thay đổi trước khi có nhật ký. Không
                hiển thị đáp án khảo sát hoặc nội dung trao đổi riêng.
              </p>
            )}
            {!data.content.length ? (
              <p className="profile-empty">Chưa có dữ liệu trong mục này.</p>
            ) : (
              <div className="profile-records">
                {data.content.map((row) => (
                  <article className="profile-record" key={row.id ?? row.orderId}>
                    {kind === 'addresses' && (
                      <>
                        <h3>
                          {row.recipientName}{' '}
                          {row.defaultAddress && <span className="admin-status">Mặc định</span>}
                        </h3>
                        <p>{row.phone}</p>
                        <p>
                          {[row.addressLine, row.ward, row.district, row.province]
                            .filter(Boolean)
                            .join(', ')}
                        </p>
                        {row.label && <small>{row.label}</small>}
                      </>
                    )}
                    {kind === 'orders' && (
                      <>
                        <div className="profile-row">
                          <h3>Đơn #{row.orderCode}</h3>
                          <strong>{money(row.totalAmount)}</strong>
                        </div>
                        <p>{date(row.createdAt)}</p>
                        <p>
                          {displayOrderLabel(row, orderLabels)} ·{' '}
                          {paymentLabels[row.paymentStatus] || row.paymentStatus}
                        </p>
                        <p>
                          {row.paymentMethod === 'COD'
                            ? 'Thanh toán khi nhận hàng'
                            : row.paymentMethod}{' '}
                          · Đổi trả: {returnLabels[row.returnStatus || 'NONE'] || row.returnStatus}
                        </p>
                        <OrderDetailButton
                          orderId={row.id}
                          detailId={detailId}
                          onDetail={onDetail}
                        />
                      </>
                    )}
                    {kind === 'activities' && (
                      <ActivityRecord row={row} detailId={detailId} onDetail={onDetail} />
                    )}
                    {kind === 'feedback' && (
                      <>
                        <h3>{row.productName}</h3>
                        <p>
                          {row.rating}/5 sao · {date(row.createdAt)}
                        </p>
                        <p>{row.comment || 'Không có bình luận'}</p>
                        <p>
                          {feedbackLabels[row.status] || row.status} ·{' '}
                          {row.hidden ? 'Đã ẩn' : 'Công khai'}
                        </p>
                        {row.adminResponse && (
                          <div className="profile-reply">
                            <b>Phản hồi của shop</b>
                            <p>{row.adminResponse}</p>
                          </div>
                        )}
                      </>
                    )}
                    {kind === 'surveys' && (
                      <>
                        <h3>
                          {row.title} {row.deleted && <span className="admin-status">Đã xóa</span>}
                        </h3>
                        <p>Hoàn thành: {date(row.createdAt)}</p>
                        <p>
                          {row.rewarded
                            ? 'Đã nhận voucher thưởng'
                            : 'Không có voucher thưởng được cấp'}
                        </p>
                      </>
                    )}
                    {kind === 'vouchers' && (
                      <>
                        <h3>{row.code}</h3>
                        <strong>
                          {row.discountType === 'PERCENTAGE'
                            ? `${row.discountValue}%`
                            : money(row.discountValue)}
                        </strong>
                        <p>{row.description}</p>
                        <p>
                          Đơn tối thiểu: {money(row.minOrderAmount)}
                          {row.maxDiscountAmount != null &&
                            ` · Giảm tối đa: ${money(row.maxDiscountAmount)}`}
                        </p>
                        <p>
                          Từ {date(row.startsAt)} · Hạn dùng:{' '}
                          {row.expiresAt ? date(row.expiresAt) : 'Không giới hạn'}
                        </p>
                        <span className="admin-status">
                          {voucherLabels[row.status] || row.status}
                        </span>
                      </>
                    )}
                    {kind === 'voucher-usages' && (
                      <>
                        <h3>{row.code}</h3>
                        <p>
                          Đơn #{row.orderCode} · {date(row.createdAt)}
                        </p>
                        <p>Tiền giảm trên đơn: {money(row.discountAmount)}</p>
                        <p>
                          {orderLabels[row.orderStatus] || row.orderStatus} ·{' '}
                          {releaseLabels[row.releaseStatus]}
                        </p>
                        <OrderDetailButton
                          orderId={row.orderId}
                          detailId={detailId}
                          onDetail={onDetail}
                        />
                      </>
                    )}
                  </article>
                ))}
              </div>
            )}
            {(data.totalPages > 1 || page > 0) && (
              <div className="admin-pagination">
                <span>
                  Trang {page + 1}/{Math.max(1, data.totalPages)}
                </span>
                <div>
                  <button disabled={page === 0 || loading} onClick={() => setPage(page - 1)}>
                    Trước
                  </button>
                  <button
                    disabled={page + 1 >= data.totalPages || loading}
                    onClick={() => setPage(page + 1)}
                  >
                    Sau
                  </button>
                </div>
              </div>
            )}
          </>
        )
      )}
    </section>
  );
}

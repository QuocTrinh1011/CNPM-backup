import React, { useCallback, useMemo, useRef, useState } from 'react';
import { RefreshCw } from 'lucide-react';
import { hasReturn, showReturn, returnLabel } from '../../../shared/utils/order-display';
import {
  useManagerFilters,
  managerQuery,
  vietnamDateRange,
} from '../../../shared/hooks/useManagerFilters';
import ManagerOrderDetail from '../ManagerOrderDetail';
import { useManagerList } from '../../../shared/hooks/useManagerResource';
import { isFinalOrder } from '../order-transitions';
import {
  money,
  pageData,
  orderStatuses,
  orderStatusOptions,
  paymentMethodLabels,
  paymentStatusLabels,
  formatDate,
} from '../manager-data';
import {
  OrderBadge,
  PanelLoading,
  Table,
  ListError,
  PageControls,
  PanelTitle,
} from '../ManagerComponents';
import { FilterBar, Tabs, ManagerDialog } from '../ManagerKit';
import { adminApi, adminEndpoints } from '../../../api/manager-api';

const orderQuickTabs = [
  { key: '', label: 'Tất cả' },
  { key: 'PENDING', label: 'Chờ xác nhận' },
  { key: 'CONFIRMED', label: 'Đã xác nhận' },
  { key: 'SHIPPED', label: 'Đang giao' },
  { key: 'DELIVERED', label: 'Đã giao' },
  { key: 'COMPLETED', label: 'Khách đã nhận' },
  { key: 'CANCELLED', label: 'Đã hủy' },
  { key: 'RETURN', label: 'Đổi trả' },
];

export default function Orders({ notify }) {
  const [filters, changeFilters] = useManagerFilters({
    status: '',
    q: '',
    paymentStatus: '',
    paymentReview: '',
    paymentMethod: '',
    fromDate: '',
    toDate: '',
    sort: 'createdAt',
    direction: 'DESC',
    page: '0',
  });
  const page = Number(filters.page) || 0,
    setPage = (value) => changeFilters({ page: String(value) });
  const status = filters.status,
    setStatus = (value) => changeFilters({ status: value });
  const search = filters.q,
    setSearch = (value) => changeFilters({ q: value });
  const activeFilters = [
    filters.paymentMethod && {
      key: 'paymentMethod',
      label: filters.paymentMethod === 'COD' ? 'Kênh Tiền mặt COD' : 'Kênh Cổng PayOS QR',
    },
    filters.paymentStatus && {
      key: 'paymentStatus',
      label: `Thanh toán: ${paymentStatusLabels[filters.paymentStatus] || filters.paymentStatus}`,
    },
    filters.paymentReview && {
      key: 'paymentReview',
      label: filters.paymentReview === 'true' ? 'Cần đối soát' : 'Không cảnh báo',
    },
    filters.fromDate && { key: 'fromDate', label: `Từ ${filters.fromDate}` },
    filters.toDate && { key: 'toDate', label: `Đến ${filters.toDate}` },
    (filters.sort !== 'createdAt' || filters.direction !== 'DESC') && {
      key: 'sort',
      label: `${filters.sort === 'totalAmount' ? 'Tổng tiền' : filters.sort === 'orderCode' ? 'Mã đơn' : 'Ngày đặt'} · ${filters.direction === 'ASC' ? 'Tăng' : 'Giảm'}`,
    },
  ].filter(Boolean);
  const query = useMemo(
    () => ({
      status: filters.status,
      q: filters.q,
      paymentStatus: filters.paymentStatus,
      paymentReview: filters.paymentReview,
      sort: filters.sort,
      direction: filters.direction,
      page,
      ...vietnamDateRange(filters.fromDate, filters.toDate),
    }),
    [filters, page],
  );
  const summaryEndpoint = useCallback(
    () =>
      '/api/manager/orders/summary?' +
      managerQuery({
        q: query.q,
        paymentStatus: query.paymentStatus,
        paymentReview: query.paymentReview,
        from: query.from,
        to: query.to,
      }),
    [query.q, query.paymentStatus, query.paymentReview, query.from, query.to],
  );
  const { data: counts } = useManagerList(summaryEndpoint);
  const [detailId, setDetailId] = useState(null);
  const detailOpener = useRef(null);
  const detailEndpoint = useCallback(() => adminEndpoints.order(detailId), [detailId]);
  const {
    data: detailData,
    loading: detailLoading,
    error: detailError,
    load: reloadDetail,
  } = useManagerList(detailEndpoint, { enabled: detailId !== null });
  const detail =
    detailId === null ? null : detailData?.id === detailId ? detailData : { id: detailId };
  const [updatingId, setUpdatingId] = useState(null);
  const [cancelOrder, setCancelOrder] = useState(null);
  const [cancelReason, setCancelReason] = useState('');
  const [cancelError, setCancelError] = useState('');
  const openCancel = (order) => {
    setCancelOrder(order);
    setCancelReason('');
    setCancelError('');
  };
  const closeCancel = () => {
    if (updatingId === null) setCancelOrder(null);
  };
  const changeStatus = (order, nextStatus) =>
    nextStatus === 'CANCELLED' ? openCancel(order) : update(order.id, nextStatus);
  const endpoint = useCallback(() => adminEndpoints.orders(query), [query]);
  const {
    data: previousData,
    load,
    loading,
    error,
    stale,
  } = useManagerList(endpoint, { keepPreviousData: true });
  const data = stale ? null : previousData;
  const update = async (id, status, reason) => {
    if (updatingId !== null) return;
    setUpdatingId(id);
    setCancelError('');
    try {
      await adminApi(adminEndpoints.orderStatus(id), {
        method: 'PATCH',
        body: {
          status,
          ...(reason !== undefined ? { reason: reason.trim() } : {}),
        },
      });
      notify('Đã cập nhật đơn hàng.');
      if (detailId === id) await reloadDetail(true);
      setCancelOrder(null);
      await load();
    } catch (error) {
      if (status === 'CANCELLED') setCancelError(error.message);
      notify(error.message, 'error');
    } finally {
      setUpdatingId(null);
    }
  };
  const showDetail = (id, opener) => {
    detailOpener.current = opener;
    if (detailId === id) void reloadDetail();
    else setDetailId(id);
  };
  const closeDetail = () => {
    setDetailId(null);
    detailOpener.current?.focus();
  };
  const orders = pageData(data);
  const filteredOrders = useMemo(
    () =>
      filters.paymentMethod
        ? orders.filter((order) => order.paymentMethod === filters.paymentMethod)
        : orders,
    [orders, filters.paymentMethod],
  );
  const tabs = orderQuickTabs.map((tab) => ({
    key: tab.key,
    label: tab.label,
    count: counts?.[tab.key || 'ALL'],
  }));
  const chips = activeFilters.map((item) => ({
    key: item.key,
    label: item.label,
    onRemove: () =>
      changeFilters(
        item.key === 'sort' ? { sort: 'createdAt', direction: 'DESC' } : { [item.key]: '' },
      ),
  }));

  if (loading && !previousData) return <PanelLoading />;
  if (error)
    return (
      <div className="admin-panel">
        <ListError message={error} onRetry={load} />
      </div>
    );
  return (
    <div className="admin-panel">
      <PanelTitle
        title="Danh sách đơn hàng"
        subtitle="Theo dõi và cập nhật tiến trình giao hàng."
      />
      <Tabs
        tabs={tabs}
        value={status}
        ariaLabel="Lọc nhanh trạng thái đơn"
        onChange={(value) => {
          setStatus(value);
          setPage(0);
        }}
      />
      <FilterBar
        search={search}
        onSearch={setSearch}
        placeholder="Tìm theo mã đơn, khách hàng..."
        searchLabel="Tìm đơn hàng"
        filters={
          <div className="admin-order-filter-select">
            <label htmlFor="admin-order-status">Lọc trạng thái</label>
            <select
              id="admin-order-status"
              value={status}
              onChange={(event) => {
                setStatus(event.target.value);
                setPage(0);
              }}
            >
              <option value="">Tất cả đơn hàng</option>
              <option value="RETURN">Tất cả đổi trả</option>
              <option value="RETURN_REQUESTED">Đổi trả — chờ xử lý</option>
              <option value="RETURN_APPROVED">Đổi trả — đã chấp thuận</option>
              <option value="RETURN_REJECTED">Đổi trả — đã từ chối</option>
              <option value="RETURN_COMPLETED">Đổi trả — hoàn tất</option>
              {orderStatuses.map(([value, label]) => (
                <option key={value} value={value}>
                  {label}
                </option>
              ))}
            </select>
          </div>
        }
        actions={
          <>
            <span className="manager-toolbar-count">{data?.totalElements ?? 0} đơn hàng</span>
            <button
              type="button"
              className="manager-icon-btn"
              onClick={load}
              aria-label="Tải lại trạng thái thanh toán"
            >
              <RefreshCw size={16} />
            </button>
          </>
        }
        chips={chips}
        advanced={
          <>
            <label>
              Kênh thanh toán
              <select
                value={filters.paymentMethod || ''}
                onChange={(event) => changeFilters({ paymentMethod: event.target.value })}
              >
                <option value="">Tất cả kênh</option>
                <option value="PAYOS">Cổng PayOS QR</option>
                <option value="COD">Tiền mặt COD</option>
              </select>
            </label>
            <label>
              Thanh toán
              <select
                value={filters.paymentStatus}
                onChange={(e) => changeFilters({ paymentStatus: e.target.value })}
              >
                <option value="">Tất cả</option>
                <option value="COD">COD</option>
                <option value="PENDING">Chờ thanh toán</option>
                <option value="PAID">Đã thanh toán</option>
                <option value="EXPIRED">Hết hạn</option>
                <option value="FAILED">Thất bại</option>
                <option value="CANCELLED">Đã hủy thanh toán</option>
              </select>
            </label>
            <label>
              Đối soát PayOS
              <select
                value={filters.paymentReview}
                onChange={(e) => changeFilters({ paymentReview: e.target.value })}
              >
                <option value="">Tất cả</option>
                <option value="true">Thanh toán cần kiểm tra</option>
                <option value="false">Không có cảnh báo</option>
              </select>
            </label>
            <label>
              Từ ngày
              <input
                type="date"
                value={filters.fromDate}
                onChange={(e) => changeFilters({ fromDate: e.target.value })}
              />
            </label>
            <label>
              Đến ngày
              <input
                type="date"
                value={filters.toDate}
                onChange={(e) => changeFilters({ toDate: e.target.value })}
              />
            </label>
            <label>
              Sắp xếp
              <select
                value={filters.sort}
                onChange={(e) => changeFilters({ sort: e.target.value })}
              >
                <option value="createdAt">Ngày đặt</option>
                <option value="totalAmount">Tổng tiền</option>
                <option value="orderCode">Mã đơn</option>
              </select>
            </label>
            <label>
              Thứ tự
              <select
                value={filters.direction}
                onChange={(e) => changeFilters({ direction: e.target.value })}
              >
                <option value="DESC">Giảm dần</option>
                <option value="ASC">Tăng dần</option>
              </select>
            </label>
          </>
        }
      />
      <div className={`order-layout${detail ? ' has-detail' : ''}`}>
        <div className="order-list">
          <div className="admin-order-table">
            <Table
              headers={[
                'Mã đơn',
                'Ngày lập hóa đơn',
                'Thanh toán',
                'Tổng tiền',
                'Trạng thái',
                'Thao tác',
              ]}
            >
              {filteredOrders.map((order) => (
                <tr key={order.id}>
                  <td>
                    <span className="admin-order-code-badge">#{order.orderCode}</span>
                  </td>
                  <td>{formatDate(order.createdAt)}</td>
                  <td>
                    <span className="admin-payment-method">
                      {paymentMethodLabels[order.paymentMethod] || order.paymentMethod || '—'}
                    </span>
                    {order.paymentMethod === 'PAYOS' && (
                      <small
                        className={`admin-table-subline admin-payment-status-pill ${
                          order.paymentStatus === 'PAID'
                            ? 'is-paid'
                            : order.paymentStatus === 'PENDING'
                              ? 'is-pending'
                              : ''
                        }`}
                        aria-label="Trạng thái thanh toán"
                      >
                        {paymentStatusLabels[order.paymentStatus] || order.paymentStatus || '—'}
                      </small>
                    )}
                  </td>
                  <td className="admin-order-total-cell">
                    <strong>{money(order.totalAmount)}</strong>
                  </td>
                  <td>
                    <OrderBadge status={order.status} order={order} />
                  </td>
                  <td>
                    <div className="admin-order-actions">
                      <select
                        className={`admin-inline-status-select${
                          isFinalOrder(order.status) || hasReturn(order) ? ' is-locked' : ''
                        }`}
                        aria-label={`Cập nhật trạng thái đơn ${order.orderCode}`}
                        disabled={
                          updatingId !== null || isFinalOrder(order.status) || hasReturn(order)
                        }
                        value={order.status}
                        onChange={(event) => changeStatus(order, event.target.value)}
                      >
                        {(showReturn(order)
                          ? [
                              [
                                order.status,
                                ['REJECTED', 'COMPLETED'].includes(order.returnStatus)
                                  ? returnLabel(order.returnStatus)
                                  : 'Đang đổi trả',
                              ],
                            ]
                          : orderStatusOptions(order.status, order)
                        ).map(([value, label]) => (
                          <option key={value} value={value}>
                            {label}
                          </option>
                        ))}
                      </select>
                      <button
                        className="admin-action"
                        aria-expanded={detailId === order.id}
                        onClick={(event) => showDetail(order.id, event.currentTarget)}
                      >
                        Chi tiết
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </Table>
          </div>
          <div className="admin-order-cards">
            {filteredOrders.length ? (
              filteredOrders.map((order) => (
                <article className="admin-order-card" key={order.id}>
                  <div>
                    <b>#{order.orderCode}</b>
                    <OrderBadge status={order.status} order={order} />
                  </div>
                  <small>{formatDate(order.createdAt)}</small>
                  <p>{paymentMethodLabels[order.paymentMethod] || order.paymentMethod || '—'}</p>
                  {order.paymentMethod === 'PAYOS' && (
                    <p aria-label="Trạng thái thanh toán">
                      {paymentStatusLabels[order.paymentStatus] || order.paymentStatus || '—'}
                    </p>
                  )}
                  <strong>{money(order.totalAmount)}</strong>
                  <div className="admin-order-actions">
                    <select
                      className={
                        isFinalOrder(order.status) || hasReturn(order) ? 'is-locked' : undefined
                      }
                      aria-label={`Cập nhật trạng thái đơn ${order.orderCode}`}
                      disabled={
                        updatingId !== null || isFinalOrder(order.status) || hasReturn(order)
                      }
                      value={order.status}
                      onChange={(event) => changeStatus(order, event.target.value)}
                    >
                      {(showReturn(order)
                        ? [
                            [
                              order.status,
                              ['REJECTED', 'COMPLETED'].includes(order.returnStatus)
                                ? returnLabel(order.returnStatus)
                                : 'Đang đổi trả',
                            ],
                          ]
                        : orderStatusOptions(order.status, order)
                      ).map(([value, label]) => (
                        <option key={value} value={value}>
                          {label}
                        </option>
                      ))}
                    </select>
                    <button
                      className="admin-action"
                      aria-expanded={detailId === order.id}
                      onClick={(event) => showDetail(order.id, event.currentTarget)}
                    >
                      Xem chi tiết
                    </button>
                  </div>
                </article>
              ))
            ) : (
              <div className="admin-order-empty">Không có đơn hàng trong trạng thái này.</div>
            )}
          </div>
          <PageControls
            page={page}
            totalPages={data?.totalPages || 0}
            totalElements={data?.totalElements}
            onPage={setPage}
          />
        </div>
        {detail && (
          <ManagerOrderDetail
            key={detailId}
            inline
            detail={detail}
            loading={detailLoading || (!detailError && detailData?.id !== detailId)}
            error={detailError}
            onRetry={() => reloadDetail()}
            onClose={closeDetail}
            onCancel={openCancel}
          />
        )}
      </div>
      {cancelOrder && (
        <ManagerDialog
          open
          onClose={closeCancel}
          size="sm"
          title={`${cancelOrder.status === 'CANCELLED' ? 'Bổ sung lý do hủy đơn' : 'Hủy đơn hàng'} #${cancelOrder.orderCode}`}
          description="Lý do này sẽ được gửi đến người mua trong mục Thông báo."
        >
          <form
            onSubmit={(event) => {
              event.preventDefault();
              if (cancelReason.trim() && cancelReason.trim().length <= 1000)
                update(cancelOrder.id, 'CANCELLED', cancelReason);
            }}
          >
            <label htmlFor="admin-cancel-reason">Lý do hủy đơn</label>
            <textarea
              id="admin-cancel-reason"
              required
              maxLength={1000}
              value={cancelReason}
              disabled={updatingId !== null}
              onChange={(event) => setCancelReason(event.target.value)}
            />
            <small className="manager-dialog__hint">{cancelReason.length}/1000 ký tự</small>
            {cancelError && (
              <p role="alert" className="danger-text">
                {cancelError}
              </p>
            )}
            <div className="admin-dialog-actions">
              <button type="button" onClick={closeCancel} disabled={updatingId !== null}>
                Quay lại
              </button>
              <button
                type="submit"
                className="admin-primary admin-danger-button"
                disabled={updatingId !== null || !cancelReason.trim()}
              >
                {updatingId !== null
                  ? 'Đang lưu...'
                  : cancelOrder.status === 'CANCELLED'
                    ? 'Lưu lý do'
                    : 'Xác nhận hủy'}
              </button>
            </div>
          </form>
        </ManagerDialog>
      )}
    </div>
  );
}

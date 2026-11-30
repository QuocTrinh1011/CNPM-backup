import AdminOrganizationOverview from "./AdminOrganizationOverview";
import AdminSecurityOverview from "./AdminSecurityOverview";
import React, { useEffect, useMemo, useState } from 'react';
import { Activity, AlertTriangle, ArrowDownRight, ArrowUpRight, BarChart3, ChevronRight, CreditCard, Layers, Package, RefreshCw, ShieldCheck, ShoppingBag, Users } from 'lucide-react';
import { adminApi } from '../../api/api';
import './styles/admin-dashboard.css';

const CURRENT_YEAR = new Date().getFullYear();
const REPORT_TABS = [
  ['finance', 'Tài chính'],
  ['products', 'Sản phẩm'],
  ['customers', 'Khách hàng'],
  ['employees', 'Nhân viên'],
];
function formatMoney(value) {
  const amount = Number(value) || 0;
  return new Intl.NumberFormat('vi-VN', { style: 'currency', currency: 'VND', maximumFractionDigits: 0 }).format(amount);
}

function formatVnd(value) {
  return new Intl.NumberFormat('vi-VN', { style: 'currency', currency: 'VND' }).format(value);
}

function formatCompactMoney(value) {
  if (value >= 1_000_000) return `${(value / 1_000_000).toFixed(1)} tr`;
  if (value >= 1_000) return `${(value / 1_000).toFixed(0)} k`;
  return `${value} đ`;
}

function MultiViewDonutChart({ slices, totalNumber, centerValue, centerLabel, unit = '' }) {
  const radius = 38;
  const circumference = 2 * Math.PI * radius;
  const computedSlices = useMemo(() => {
    let accumulated = 0;
    return slices.map((item) => {
      const percentage = totalNumber > 0 ? item.value / totalNumber : 0;
      const strokeLength = percentage * circumference;
      const strokeDashoffset = -accumulated;
      accumulated += strokeLength;
      return { ...item, percentage: Math.round(percentage * 100), strokeLength, strokeDashoffset };
    });
  }, [slices, totalNumber, circumference]);

  return (
    <div className="hallmark-donut-layout">
      <div className="hallmark-chart-viewport">
        <svg viewBox="0 0 100 100" className="hallmark-donut-svg" aria-hidden="true">
          <circle cx="50" cy="50" r={radius} className="hallmark-donut-bg-track" fill="transparent" strokeWidth="10" />
          {computedSlices.map((slice) => (
            <circle key={slice.id} cx="50" cy="50" r={radius} fill="transparent" stroke={slice.color || '#94a3b8'}
              strokeWidth="10" strokeDasharray={`${slice.strokeLength} ${circumference}`} strokeDashoffset={slice.strokeDashoffset}
              className="hallmark-donut-segment">
              <title>{`${slice.label}: ${slice.displayValue || slice.value} (${slice.percentage}%)`}</title>
            </circle>
          ))}
        </svg>
        <div className="hallmark-chart-center"><span className="hallmark-center-val">{centerValue}</span><span className="hallmark-center-lbl">{centerLabel}</span></div>
      </div>
      <div className="hallmark-legend-list">
        {computedSlices.map((slice) => (
          <div key={slice.id} className="hallmark-legend-row">
            <div className="hallmark-legend-identity"><span className="hallmark-color-dot" style={{ backgroundColor: slice.color }} /><span className="hallmark-role-title">{slice.label}</span></div>
            <div className="hallmark-legend-stats"><span className="hallmark-stats-count">{slice.displayValue || `${slice.value} ${unit}`}</span><span className="hallmark-stats-percent">({slice.percentage}%)</span></div>
          </div>
        ))}
      </div>
    </div>
  );
}

function ReportTable({ label, columns, rows, renderRow }) {
  return (
    <div className="admin-stat-table-wrap">
      <table aria-label={label}>
        <thead><tr>{columns.map((column) => <th key={column}>{column}</th>)}</tr></thead>
        <tbody>
          {rows.length ? rows.map(renderRow) : (
            <tr><td colSpan={columns.length} className="admin-stat-empty">Chưa có dữ liệu trong kỳ này.</td></tr>
          )}
        </tbody>
      </table>
    </div>
  );
}

function PaginatedReportTable({ label, columns, rows, renderRow, entityLabel }) {
  const [page, setPage] = useState(0);
  const pageSize = 4;
  const pageCount = Math.max(1, Math.ceil(rows.length / pageSize));
  const currentPage = Math.min(page, pageCount - 1);
  const visibleRows = rows.slice(currentPage * pageSize, (currentPage + 1) * pageSize);

  useEffect(() => setPage(0), [rows]);

  return <>
    <ReportTable label={label} columns={columns} rows={visibleRows} renderRow={renderRow} />
    {rows.length > pageSize && <nav className="admin-pagination" aria-label={`Phân trang ${entityLabel}`}>
      <span aria-live="polite">Hiển thị {currentPage * pageSize + 1}–{Math.min((currentPage + 1) * pageSize, rows.length)} trong {rows.length} {entityLabel}</span>
      <div>
        <button type="button" disabled={currentPage === 0} onClick={() => setPage(currentPage - 1)}>Trước</button>
        <span aria-live="polite">Trang {currentPage + 1} / {pageCount}</span>
        <button type="button" disabled={currentPage + 1 >= pageCount} onClick={() => setPage(currentPage + 1)}>Sau</button>
      </div>
    </nav>}
  </>;
}

function CustomerTable({ rows }) {
  return <ReportTable
    label="Khách hàng chi tiêu nhiều"
    columns={['Khách hàng', 'Email', 'Số đơn', 'Tổng mua']}
    rows={rows}
    renderRow={(row) => <tr key={row.customerId}>
      <td><strong>{row.fullName || 'Khách hàng'}</strong></td>
      <td>{row.email || '—'}</td>
      <td>{row.orderCount || 0}</td>
      <td>{formatMoney(row.totalSpent)}</td>
    </tr>}
  />;
}

function QuarterCell({ amount, count, countLabel }) {
  return <span className="admin-quarterly-cell"><strong>{formatMoney(amount)}</strong><small>{count} {countLabel}</small></span>;
}

function AnnualProductSalesTable({ report }) {
  const years = report?.years || [];
  const rows = report?.annualProducts || [];
  return <PaginatedReportTable
    label="Doanh thu và số lượng bán theo sản phẩm và năm"
    columns={['SẢN PHẨM', ...years.map(String), 'TỔNG CỘNG']}
    rows={rows}
    entityLabel="sản phẩm"
    renderRow={(row) => <tr key={row.productId}>
      <td className="admin-quarterly-entity"><strong>{row.productName}</strong></td>
      {years.map((year, index) => <td key={year}><QuarterCell amount={row.yearlyRevenue?.[index]} count={row.yearlyQuantities?.[index] || 0} countLabel="sp" /></td>)}
      <td><QuarterCell amount={row.totalRevenue} count={row.totalQuantity} countLabel="sp" /></td>
    </tr>}
  />;
}

function FinanceQuarterlyTable({ report }) {
  const quarters = Array.from({ length: 4 }, () => ({ income: 0, expense: 0 }));
  (report?.trend || []).forEach((month, index) => {
    const quarter = Math.floor(index / 3);
    if (quarter >= 0 && quarter < 4) {
      quarters[quarter].income += Number(month.income) || 0;
      quarters[quarter].expense += Number(month.expense) || 0;
    }
  });
  const total = (key) => quarters.reduce((sum, quarter) => sum + quarter[key], 0);
  const rows = [
    { label: 'Tổng thu', key: 'income' },
    { label: 'Tổng chi', key: 'expense' },
    { label: 'Lợi nhuận', key: 'profit' },
  ];

  return <ReportTable
    label={`Thu chi theo quý năm ${report?.year ?? CURRENT_YEAR}`}
    columns={['CHỈ TIÊU', `NĂM ${report?.year ?? CURRENT_YEAR}`, 'Q1', 'Q2', 'Q3', 'Q4', 'TỔNG CỘNG']}
    rows={rows}
    renderRow={(row) => {
      const values = quarters.map((quarter) => row.key === 'profit' ? quarter.income - quarter.expense : quarter[row.key]);
      const totalValue = total(row.key === 'profit' ? 'income' : row.key) - (row.key === 'profit' ? total('expense') : 0);
      const isProfit = row.key === 'profit';
      return <tr key={row.key} className={isProfit ? (totalValue >= 0 ? 'admin-finance-profit-positive' : 'admin-finance-profit-negative') : ''}>
        <td><strong>{row.label}</strong></td>
        <td>{formatMoney(totalValue)}</td>
        {values.map((amount, index) => <td key={index}>{formatMoney(amount)}</td>)}
        <td><strong>{formatMoney(totalValue)}</strong></td>
      </tr>;
    }}
  />;
}

function QuarterlyEmployeeTable({ rows }) {
  const grouped = new Map();
  for (const item of rows) {
    const key = item.employeeId == null ? `unknown:${item.fullName || 'employee'}` : String(item.employeeId);
    if (!grouped.has(key)) {
      grouped.set(key, {
        employeeId: item.employeeId,
        fullName: item.fullName,
        email: item.email,
        quarters: Array.from({ length: 4 }, () => ({ receiptCount: 0, totalReceiptCost: 0 })),
      });
    }
    const quarter = Number(item.quarter);
    if (quarter >= 1 && quarter <= 4) {
      grouped.get(key).quarters[quarter - 1] = {
        receiptCount: Number(item.receiptCount) || 0,
        totalReceiptCost: Number(item.totalReceiptCost) || 0,
      };
    }
  }
  const reportRows = [...grouped.values()].map((row) => ({
    ...row,
    receiptCount: row.quarters.reduce((total, quarter) => total + quarter.receiptCount, 0),
    totalReceiptCost: row.quarters.reduce((total, quarter) => total + quarter.totalReceiptCost, 0),
  })).sort((left, right) => right.totalReceiptCost - left.totalReceiptCost || left.fullName.localeCompare(right.fullName, 'vi'));

  return <PaginatedReportTable
    label="Phiếu nhập kho theo nhân viên và quý"
    columns={['NHÂN VIÊN', 'Q1', 'Q2', 'Q3', 'Q4', 'TỔNG CHI']}
    rows={reportRows}
    entityLabel="nhân viên"
    renderRow={(row, index) => <tr key={row.employeeId ?? `unknown-${index}`}>
      <td className="admin-quarterly-entity"><strong>{row.fullName || 'Hệ thống / Không xác định'}</strong><small>{row.email || 'Không có email'}</small></td>
      {row.quarters.map((quarter, quarterIndex) => <td key={quarterIndex}><QuarterCell amount={quarter.totalReceiptCost} count={quarter.receiptCount} countLabel="phiếu" /></td>)}
      <td><QuarterCell amount={row.totalReceiptCost} count={row.receiptCount} countLabel="phiếu" /></td>
    </tr>}
  />;
}

function ReportTableState({ loading, error, onRetry, loadingMessage }) {
  if (loading) return <div className="admin-stat-message admin-quarterly-state" role="status"><RefreshCw size={15} className="admin-stat-spin" />{loadingMessage}</div>;
  if (error) return <div className="admin-stat-error admin-quarterly-state" role="alert"><AlertTriangle size={16} /><span>{error}</span><button type="button" className="hallmark-link-btn" onClick={onRetry}>Thử lại</button></div>;
  return null;
}

function QuickLinks({ go, managerUrl }) {
  return (
    <section className="admin-stat-panel" aria-labelledby="admin-stat-quick-links">
      <div className="admin-stat-heading">
        <div><h2 id="admin-stat-quick-links">Lối tắt quản trị</h2><p>Mở nhanh các khu vực quản trị hệ thống.</p></div>
      </div>
      <div className="admin-stat-quick-links">
        <button type="button" onClick={() => go('/admin/accounts')}><ShieldCheck size={17} /><span>Tài khoản nội bộ</span><ChevronRight size={16} /></button>
        <button type="button" onClick={() => go('/admin/products')}><Package size={17} /><span>Loại sản phẩm</span><ChevronRight size={16} /></button>
        <a href={managerUrl}><Layers size={17} /><span>Cổng quản lý Manager</span><ChevronRight size={16} /></a>
      </div>
      <div className="admin-stat-governance"><ShieldCheck size={16} /><span>Admin quản trị tài khoản và hệ thống; nghiệp vụ bán hàng, đơn hàng và kho thực hiện trong Manager Portal.</span></div>
    </section>
  );
}

export default function AdminDashboard({ session, go, managerUrl }) {
  const [activeTab, setActiveTab] = useState('roles');
  const [activeReportTab, setActiveReportTab] = useState('finance');
  const [data, setData] = useState(null);
  const [quarterlyData, setQuarterlyData] = useState(null);
  const [annualProductData, setAnnualProductData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [quarterlyLoading, setQuarterlyLoading] = useState(true);
  const [annualProductLoading, setAnnualProductLoading] = useState(true);
  const [error, setError] = useState('');
  const [quarterlyError, setQuarterlyError] = useState('');
  const [annualProductError, setAnnualProductError] = useState('');
  const [retry, setLocalRetry] = useState(0);

  const roleChartData = useMemo(() => ({
    slices: [
      { id: 'ADMIN', label: 'Admin hệ thống', value: 1, displayValue: '1 vị trí (10%)', color: '#6366f1' },
      { id: 'MANAGER_SALES', label: 'Quản lý Bán hàng', value: 1, displayValue: '1 vị trí (10%)', color: '#0ea5e9' },
      { id: 'MANAGER_WAREHOUSE', label: 'Quản lý Kho', value: 1, displayValue: '1 vị trí (10%)', color: '#f59e0b' },
      { id: 'MANAGER_HR', label: 'Quản lý Nhân sự', value: 1, displayValue: '1 vị trí (10%)', color: '#10b981' },
      { id: 'EMPLOYEE_SALES', label: 'Nhân viên Bán hàng', value: 3, displayValue: '3 nhân sự (30%)', color: '#38bdf8' },
      { id: 'EMPLOYEE_WAREHOUSE', label: 'Nhân viên Kiểm kho', value: 3, displayValue: '3 nhân sự (30%)', color: '#fbbf24' },
    ],
    totalNumber: 10,
    centerValue: '10',
    centerLabel: 'Nhân sự',
    unit: '',
  }), []);

  const paymentChartData = useMemo(() => {
    const payosAmount = 18450000;
    const codAmount = 8250000;
    const totalRevenue = payosAmount + codAmount;
    return {
      slices: [
        { id: 'PAYOS', label: 'Cổng PayOS QR (Trực tuyến)', value: payosAmount, displayValue: formatVnd(payosAmount), color: '#6366f1' },
        { id: 'COD', label: 'Tiền mặt khi nhận hàng (COD)', value: codAmount, displayValue: formatVnd(codAmount), color: '#10b981' },
      ],
      totalNumber: totalRevenue,
      centerValue: formatCompactMoney(totalRevenue),
      centerLabel: 'Tổng thu',
      unit: '',
    };
  }, []);

  const orderChartData = useMemo(() => {
    const completed = 142;
    const processing = 35;
    const cancelled = 15;
    const totalOrders = completed + processing + cancelled;
    return {
      slices: [
        { id: 'COMPLETED', label: 'Hoàn tất / Đã giao', value: completed, displayValue: `${completed} đơn`, color: '#10b981' },
        { id: 'PROCESSING', label: 'Đang xử lý / Đang giao', value: processing, displayValue: `${processing} đơn`, color: '#0284c7' },
        { id: 'CANCELLED', label: 'Đã hủy / Thất bại', value: cancelled, displayValue: `${cancelled} đơn`, color: '#f43f5e' },
      ],
      totalNumber: totalOrders,
      centerValue: String(totalOrders),
      centerLabel: 'Đơn hàng',
      unit: 'đơn',
    };
  }, []);

  const currentChart = useMemo(() => {
    if (activeTab === 'payments') return {
      title: 'Cơ cấu Doanh thu theo Kênh Thanh toán',
      description: 'Tỷ trọng dòng tiền thanh toán trực tuyến PayOS QR và tiền mặt COD.',
      ...paymentChartData,
    };
    if (activeTab === 'orders') return {
      title: 'Tỷ lệ Đơn hàng theo Trạng thái',
      description: 'Đánh giá tỷ lệ đơn giao thành công, đang giao và đơn bị hủy.',
      ...orderChartData,
    };
    return {
      title: 'Cơ cấu Tổ chức & Phân bổ Nhân sự (10 vị trí)',
      description: 'Phân bổ nhân sự: 4 Quản trị viên (40%) & 6 Nhân viên tác nghiệp Bán hàng / Kiểm kho (60%).',
      ...roleChartData,
    };
  }, [activeTab, roleChartData, paymentChartData, orderChartData]);

  const reportPath = useMemo(() => `/api/admin/reports?year=${CURRENT_YEAR}`, []);

  const quarterlyPath = useMemo(() => `/api/admin/reports/quarterly?year=${CURRENT_YEAR}`, []);

  useEffect(() => {
    const controller = new AbortController();
    let current = true;
    setLoading(true);
    setError('');
    adminApi(reportPath, { signal: controller.signal })
      .then((report) => { if (current) setData(report); })
      .catch((failure) => {
        if (current && !controller.signal.aborted) setError(failure.message || 'Không tải được số liệu thống kê.');
      })
      .finally(() => { if (current) setLoading(false); });
    return () => { current = false; controller.abort(); };
  }, [reportPath, retry]);

  useEffect(() => {
    const controller = new AbortController();
    let current = true;
    setQuarterlyLoading(true);
    setQuarterlyError('');
    adminApi(quarterlyPath, { signal: controller.signal })
      .then((report) => { if (current) setQuarterlyData(report); })
      .catch((failure) => {
        if (current && !controller.signal.aborted) setQuarterlyError(failure.message || 'Không tải được số liệu theo quý.');
      })
      .finally(() => { if (current) setQuarterlyLoading(false); });
    return () => { current = false; controller.abort(); };
  }, [quarterlyPath, retry]);

  useEffect(() => {
    const controller = new AbortController();
    let current = true;
    setAnnualProductLoading(true);
    setAnnualProductError('');
    adminApi('/api/admin/reports/products-yearly', { signal: controller.signal })
      .then((report) => { if (current) setAnnualProductData(report); })
      .catch((failure) => {
        if (current && !controller.signal.aborted) {
          setAnnualProductError(failure.message || 'Không tải được báo cáo sản phẩm theo năm.');
        }
      })
      .finally(() => { if (current) setAnnualProductLoading(false); });
    return () => { current = false; controller.abort(); };
  }, [retry]);

  const trend = data?.trend || [];
  const maxTrend = Math.max(1, ...trend.flatMap((bucket) => [Number(bucket.income) || 0, Number(bucket.expense) || 0]));
  const periodLabel = `Năm ${CURRENT_YEAR}`;
  const handleReportTabSelection = (tab) => {
    setActiveReportTab(tab);
  };
  const handleReportTabKeyDown = (event, currentTab) => {
    const currentIndex = REPORT_TABS.findIndex(([id]) => id === currentTab);
    let nextIndex = currentIndex;
    if (event.key === 'ArrowRight') nextIndex = (currentIndex + 1) % REPORT_TABS.length;
    else if (event.key === 'ArrowLeft') nextIndex = (currentIndex - 1 + REPORT_TABS.length) % REPORT_TABS.length;
    else if (event.key === 'Home') nextIndex = 0;
    else if (event.key === 'End') nextIndex = REPORT_TABS.length - 1;
    else return;
    event.preventDefault();
    const nextTab = REPORT_TABS[nextIndex][0];
    handleReportTabSelection(nextTab);
    document.getElementById(`admin-stat-report-tab-${nextTab}`)?.focus();
  };

  return (
    <div className="hallmark-dashboard admin-stat-dashboard">
      <section className="hallmark-hero-banner">
        <div className="hallmark-hero-text">
          <span className="hallmark-eyebrow">BÁO CÁO HỆ THỐNG</span>
          <h2>Xin chào, {session?.email?.split('@')[0] || 'Admin'}!</h2>
          <p>Theo dõi thu chi, sản phẩm, khách hàng và hoạt động nhân viên theo kỳ.</p>
        </div>
        <button type="button" className="hallmark-link-btn admin-stat-refresh" onClick={() => setLocalRetry((value) => value + 1)}>
          <RefreshCw size={14} /> Làm mới
        </button>
      </section>

      <div className="hallmark-split-grid admin-stat-overview-grid">
        <section className="hallmark-section-box" aria-label="Biểu đồ tròn thống kê Admin">
          <div className="hallmark-section-header">
            <div><h3>{currentChart.title}</h3><p>{currentChart.description}</p></div>
            {activeTab === 'roles' ? <button className="hallmark-link-btn" onClick={() => go('/admin/accounts')}>Quản lý</button> : null}
          </div>
          <div className="hallmark-tab-control" role="tablist" aria-label="Chọn sơ đồ thống kê">
            <button type="button" role="tab" aria-selected={activeTab === 'roles'} className={`hallmark-tab-btn ${activeTab === 'roles' ? 'active' : ''}`} onClick={() => setActiveTab('roles')}>
              <Users size={14} /><span>Vai trò nội bộ</span>
            </button>
            <button type="button" role="tab" aria-selected={activeTab === 'payments'} className={`hallmark-tab-btn ${activeTab === 'payments' ? 'active' : ''}`} onClick={() => setActiveTab('payments')}>
              <CreditCard size={14} /><span>Kênh thanh toán</span>
            </button>
            <button type="button" role="tab" aria-selected={activeTab === 'orders'} className={`hallmark-tab-btn ${activeTab === 'orders' ? 'active' : ''}`} onClick={() => setActiveTab('orders')}>
              <ShoppingBag size={14} /><span>Trạng thái đơn</span>
            </button>
          </div>
          <MultiViewDonutChart slices={currentChart.slices} totalNumber={currentChart.totalNumber}
            centerValue={currentChart.centerValue} centerLabel={currentChart.centerLabel} unit={currentChart.unit} />
        </section>
        <QuickLinks go={go} managerUrl={managerUrl} />
      </div>

      <section className="admin-stat-panel admin-stat-report-controls" aria-label="Loại báo cáo">
        <div className="admin-stat-report-tabs-wrap">
          <span className="admin-stat-eyebrow">CHI TIẾT THEO LOẠI</span>
          <div className="admin-stat-report-tabs" role="tablist" aria-label="Chọn loại thống kê">
            {REPORT_TABS.map(([id, label]) => <button
              key={id}
              id={`admin-stat-report-tab-${id}`}
              className="admin-stat-report-tab"
              type="button"
              role="tab"
              aria-controls="admin-stat-report-panel"
              aria-selected={activeReportTab === id}
              tabIndex={activeReportTab === id ? 0 : -1}
              onClick={() => handleReportTabSelection(id)}
              onKeyDown={(event) => handleReportTabKeyDown(event, id)}
            >{label}</button>)}
          </div>
        </div>
      </section>

      <div
        id="admin-stat-report-panel"
        className="admin-stat-report-panel"
        role="tabpanel"
        aria-labelledby={`admin-stat-report-tab-${activeReportTab}`}
        tabIndex={0}
      >
        {activeReportTab === 'finance' && <>
          {loading ? <div className="admin-stat-panel admin-stat-message" role="status"><RefreshCw size={17} className="admin-stat-spin" />Đang tải thống kê {periodLabel.toLowerCase()}...</div> : null}
          {!loading && error ? <div className="admin-stat-panel admin-stat-error" role="alert"><AlertTriangle size={19} /><div><strong>Không tải được thống kê</strong><p>{error}</p></div><button type="button" className="hallmark-link-btn" onClick={() => setLocalRetry((value) => value + 1)}>Thử lại</button></div> : null}
          {!loading && !error && data && <section className="admin-stat-panel" aria-labelledby="admin-stat-income-heading">
            <div className="admin-stat-heading"><div><span className="admin-stat-eyebrow">01 · TÀI CHÍNH</span><h2 id="admin-stat-income-heading">Tổng thu chi</h2><p>{periodLabel} · Thu theo ngày ghi nhận thanh toán, chi theo ngày lập phiếu nhập kho.</p></div></div>
            <div className="admin-stat-summary">
              <article className="admin-stat-metric income"><div><span>Tổng thu</span><ArrowUpRight size={17} /></div><strong>{formatMoney(data.summary?.totalIncome)}</strong><small>{data.summary?.paidOrdersCount || 0} đơn đã thu tiền</small></article>
              <article className="admin-stat-metric expense"><div><span>Tổng chi nhập kho</span><ArrowDownRight size={17} /></div><strong>{formatMoney(data.summary?.totalExpense)}</strong><small>{data.summary?.stockReceiptsCount || 0} phiếu nhập kho</small></article>
              <article className="admin-stat-metric balance"><div><span>Chênh lệch</span><Activity size={17} /></div><strong>{formatMoney(data.summary?.netBalance)}</strong><small>Tổng thu trừ chi nhập kho</small></article>
            </div>
            <div className="admin-stat-trend-heading"><div><BarChart3 size={17} /><strong>Xu hướng thu chi</strong><span>Theo tháng</span></div><div className="admin-stat-legend"><span><i className="income" />Thu</span><span><i className="expense" />Chi</span></div></div>
            <div className="admin-stat-chart-scroll">
              <div className="admin-stat-chart" style={{ '--report-bucket-count': trend.length }} role="img" aria-label={`Xu hướng thu chi ${periodLabel}`}>
                {trend.map((bucket, index) => <div className="admin-stat-bucket" key={`${bucket.label}-${index}`} aria-label={`${bucket.label}: thu ${formatMoney(bucket.income)}, chi ${formatMoney(bucket.expense)}`}>
                  <div className="admin-stat-bars"><i className="income" style={{ height: `${Math.max(0, (Number(bucket.income) || 0) / maxTrend * 100)}%` }} /><i className="expense" style={{ height: `${Math.max(0, (Number(bucket.expense) || 0) / maxTrend * 100)}%` }} /></div>
                  <span>{bucket.label}</span>
                </div>)}
              </div>
            </div>
            <div className="admin-stat-trend-heading"><div><BarChart3 size={17} /><strong>Thu chi theo quý</strong><span>Năm {data.year}</span></div></div>
            <FinanceQuarterlyTable report={data} />
          </section>}
        </>}

        {activeReportTab === 'products' && <section className="admin-stat-panel" aria-labelledby="admin-stat-products-heading">
          <div className="admin-stat-heading"><div><span className="admin-stat-eyebrow">02 · SẢN PHẨM</span><h2 id="admin-stat-products-heading">Doanh thu sản phẩm theo năm</h2><p>Doanh thu và số lượng bán trong 4 năm gần nhất; tổng cộng là tổng của cả 4 năm.</p></div><Package size={20} /></div>
          <ReportTableState loading={annualProductLoading} error={annualProductError} loadingMessage="Đang tổng hợp doanh thu và số lượng sản phẩm..." onRetry={() => setLocalRetry((value) => value + 1)} />
          {!annualProductLoading && !annualProductError ? <AnnualProductSalesTable report={annualProductData} /> : null}
        </section>}

        {activeReportTab === 'customers' && <>
          {loading ? <div className="admin-stat-panel admin-stat-message" role="status"><RefreshCw size={17} className="admin-stat-spin" />Đang tải danh sách khách hàng...</div> : null}
          {!loading && error ? <div className="admin-stat-panel admin-stat-error" role="alert"><AlertTriangle size={19} /><div><strong>Không tải được thống kê khách hàng</strong><p>{error}</p></div><button type="button" className="hallmark-link-btn" onClick={() => setLocalRetry((value) => value + 1)}>Thử lại</button></div> : null}
          {!loading && !error && data && <section className="admin-stat-panel" aria-labelledby="admin-stat-customers-heading">
            <div className="admin-stat-heading"><div><span className="admin-stat-eyebrow">03 · KHÁCH HÀNG</span><h2 id="admin-stat-customers-heading">Khách hàng mua nhiều</h2><p>Xếp hạng theo tổng giá trị đơn hàng hợp lệ trong {periodLabel.toLowerCase()}.</p></div><Users size={20} /></div>
            <CustomerTable rows={data.topCustomers || []} />
          </section>}
        </>}

        {activeReportTab === 'employees' && <section className="admin-stat-panel" aria-labelledby="admin-stat-employees-heading">
          <div className="admin-stat-heading"><div><span className="admin-stat-eyebrow">04 · NHÂN VIÊN</span><h2 id="admin-stat-employees-heading">Chi phí nhập kho theo quý</h2><p>Chi phí phiếu nhập kho do từng nhân viên ghi nhận trong năm {CURRENT_YEAR}; tổng chi bằng tổng Q1–Q4.</p></div><Users size={20} /></div>
          <ReportTableState loading={quarterlyLoading} error={quarterlyError} loadingMessage="Đang tổng hợp chi phí nhập kho Q1–Q4..." onRetry={() => setLocalRetry((value) => value + 1)} />
          {!quarterlyLoading && !quarterlyError ? <QuarterlyEmployeeTable rows={quarterlyData?.employeeActivities || []} /> : null}
        </section>}
      </div>

      <AdminOrganizationOverview go={go} />
      <AdminSecurityOverview />

    </div>
  );
}

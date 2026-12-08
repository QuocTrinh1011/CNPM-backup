import AdminSecurityOverview from './AdminSecurityOverview';
import React, { useEffect, useMemo, useState } from 'react';
import {
  Activity,
  AlertTriangle,
  ArrowDownRight,
  ArrowUpRight,
  BarChart3,
  ChevronRight,
  CreditCard,
  Layers,
  Package,
  RefreshCw,
  ShieldCheck,
  ShoppingBag,
  Users,
} from 'lucide-react';
import { adminApi } from '../../api/api';
import AdminReportControls, { AdminReportActions, REPORT_TABS } from './AdminReportControls';
import { exportAdminReportToExcel } from './utils/exportAdminReport';
import './styles/admin-dashboard.css';

const CURRENT_YEAR = new Date().getFullYear();
const PERIOD_MODE_LABELS = {
  quarter: 'theo quý',
  year: 'theo năm',
  month: 'theo tháng',
};

function formatMoney(value) {
  const amount = Number(value) || 0;
  return new Intl.NumberFormat('vi-VN', {
    style: 'currency',
    currency: 'VND',
    maximumFractionDigits: 0,
  }).format(amount);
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
          <circle
            cx="50"
            cy="50"
            r={radius}
            className="hallmark-donut-bg-track"
            fill="transparent"
            strokeWidth="10"
          />
          {computedSlices.map((slice) => (
            <circle
              key={slice.id}
              cx="50"
              cy="50"
              r={radius}
              fill="transparent"
              stroke={slice.color || '#94a3b8'}
              strokeWidth="10"
              strokeDasharray={`${slice.strokeLength} ${circumference}`}
              strokeDashoffset={slice.strokeDashoffset}
              className="hallmark-donut-segment"
            >
              <title>{`${slice.label}: ${slice.displayValue || slice.value} (${slice.percentage}%)`}</title>
            </circle>
          ))}
        </svg>
        <div className="hallmark-chart-center">
          <span className="hallmark-center-val">{centerValue}</span>
          <span className="hallmark-center-lbl">{centerLabel}</span>
        </div>
      </div>
      <div className="hallmark-legend-list">
        {computedSlices.map((slice) => (
          <div key={slice.id} className="hallmark-legend-row">
            <div className="hallmark-legend-identity">
              <span className="hallmark-color-dot" style={{ backgroundColor: slice.color }} />
              <span className="hallmark-role-title">{slice.label}</span>
            </div>
            <div className="hallmark-legend-stats">
              <span className="hallmark-stats-count">
                {slice.displayValue || `${slice.value} ${unit}`}
              </span>
              <span className="hallmark-stats-percent">({slice.percentage}%)</span>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

function ReportTable({ label, columns, rows, renderRow }) {
  const isWide = columns.length > 8;

  return (
    <div
      className={`admin-stat-table-wrap${isWide ? ' is-wide' : ''}`}
      role={isWide ? 'region' : undefined}
      aria-label={isWide ? `Cuộn ngang bảng ${label.toLowerCase()}` : undefined}
      tabIndex={isWide ? 0 : undefined}
    >
      <table aria-label={label}>
        <thead>
          <tr>
            {columns.map((column) => (
              <th key={column}>{column}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.length ? (
            rows.map(renderRow)
          ) : (
            <tr>
              <td colSpan={columns.length} className="admin-stat-empty">
                Chưa có dữ liệu trong kỳ này.
              </td>
            </tr>
          )}
        </tbody>
      </table>
    </div>
  );
}

function PaginatedReportTable({
  label,
  columns,
  rows,
  renderRow,
  entityLabel,
  showAllRows = false,
  pageSize = 4,
}) {
  const [page, setPage] = useState(0);
  const pageCount = Math.max(1, Math.ceil(rows.length / pageSize));
  const currentPage = Math.min(page, pageCount - 1);
  const visibleRows = showAllRows
    ? rows
    : rows.slice(currentPage * pageSize, (currentPage + 1) * pageSize);

  useEffect(() => setPage(0), [rows]);

  return (
    <>
      <ReportTable label={label} columns={columns} rows={visibleRows} renderRow={renderRow} />
      {!showAllRows && rows.length > pageSize && (
        <nav className="admin-pagination" aria-label={`Phân trang ${entityLabel}`}>
          <span aria-live="polite">
            Hiển thị {currentPage * pageSize + 1}–
            {Math.min((currentPage + 1) * pageSize, rows.length)} trong {rows.length} {entityLabel}
          </span>
          <div>
            <button
              type="button"
              disabled={currentPage === 0}
              onClick={() => setPage(currentPage - 1)}
            >
              Trước
            </button>
            <span aria-live="polite">
              Trang {currentPage + 1} / {pageCount}
            </span>
            <button
              type="button"
              disabled={currentPage + 1 >= pageCount}
              onClick={() => setPage(currentPage + 1)}
            >
              Sau
            </button>
          </div>
        </nav>
      )}
    </>
  );
}

function QuarterCell({ amount, count, countLabel }) {
  return (
    <span className="admin-quarterly-cell">
      <strong>{formatMoney(amount)}</strong>
      <small>
        {count} {countLabel}
      </small>
    </span>
  );
}

function MatrixFinanceTable({ matrix, periodMode, year }) {
  const columns = matrix?.columns?.length
    ? matrix.columns
    : periodMode === 'month'
      ? Array.from({ length: 12 }, (_, index) => `T${index + 1}`)
      : periodMode === 'year'
        ? [String(year - 3), String(year - 2), String(year - 1), String(year)]
        : ['Q1', 'Q2', 'Q3', 'Q4'];
  const finance = matrix?.finance || {};
  const incomes = finance.income || columns.map(() => 0);
  const expenses = finance.expense || columns.map(() => 0);
  const profits =
    finance.profit ||
    columns.map((_, index) => (Number(incomes[index]) || 0) - (Number(expenses[index]) || 0));
  const totalIncome =
    finance.totalIncome ?? incomes.reduce((sum, val) => sum + (Number(val) || 0), 0);
  const totalExpense =
    finance.totalExpense ?? expenses.reduce((sum, val) => sum + (Number(val) || 0), 0);
  const totalProfit = finance.totalProfit ?? Number(totalIncome) - Number(totalExpense);

  const rows = [
    { label: 'Tổng thu', key: 'income', values: incomes, total: totalIncome },
    { label: 'Tổng chi nhập kho', key: 'expense', values: expenses, total: totalExpense },
    { label: 'Chênh lệch thu chi', key: 'profit', values: profits, total: totalProfit },
  ];

  return (
    <ReportTable
      label={`Thống kê hóa đơn ${PERIOD_MODE_LABELS[periodMode] || ''} (năm ${year})`}
      columns={['CHỈ TIÊU', ...columns, 'TC']}
      rows={rows}
      renderRow={(row) => {
        const isProfit = row.key === 'profit';
        return (
          <tr
            key={row.key}
            className={
              isProfit
                ? Number(row.total) >= 0
                  ? 'admin-finance-profit-positive'
                  : 'admin-finance-profit-negative'
                : ''
            }
          >
            <td>
              <strong>{row.label}</strong>
            </td>
            {columns.map((_, index) => (
              <td key={index}>{formatMoney(row.values[index])}</td>
            ))}
            <td>
              <strong>{formatMoney(row.total)}</strong>
            </td>
          </tr>
        );
      }}
    />
  );
}

const ENTITY_REPORTS = {
  products: {
    entity: 'sản phẩm',
    heading: 'Thống kê sản phẩm',
    chartSubject: 'sản phẩm bán chạy',
    amount: 'Doanh thu',
    count: 'Số lượng',
    unit: 'sp',
    icon: Package,
  },
  customers: {
    entity: 'khách hàng',
    heading: 'Thống kê khách hàng',
    chartSubject: 'khách hàng mua nhiều',
    amount: 'Tổng mua',
    count: 'Số đơn',
    unit: 'đơn',
    icon: Users,
  },
  employees: {
    entity: 'nhân viên',
    heading: 'Thống kê nhân viên',
    chartSubject: 'nhân viên nhập kho',
    amount: 'Chi phí nhập',
    count: 'Số phiếu',
    unit: 'phiếu',
    icon: Users,
  },
};

const TOP_LIMIT = 5;
const CHART_COLORS = ['#0ea5e9', '#f59e0b', '#10b981', '#8b5cf6', '#ec4899'];

function TopReportChart({ rows, columns, periodMode, labels, metric, onMetricChange, selected }) {
  const quantityMode = metric === 'quantity';
  const seriesKey = quantityMode ? 'counts' : 'amounts';
  const activeLabel = quantityMode ? labels.count : labels.amount;
  const chartTitle = `${activeLabel} ${PERIOD_MODE_LABELS[periodMode]}`;
  const peak = Math.max(1, ...rows.flatMap((item) => item[seriesKey] || []));
  const step = Math.ceil(peak / 4);
  const maxValue = step * 4;
  const ticks = [4, 3, 2, 1, 0].map((value) => value * step);
  const totalQuantity = rows.reduce((sum, item) => sum + (Number(item.totalCount) || 0), 0);
  const totalAmount = rows.reduce((sum, item) => sum + (Number(item.totalAmount) || 0), 0);

  return (
    <div className="admin-stat-panel admin-hot-products-chart">
      <div className="admin-report-chart-header">
        <div>
          <h3>{chartTitle}</h3>
          <p>{selected?.name || `Top ${TOP_LIMIT} ${labels.chartSubject}`}</p>
        </div>
        <div
          className="admin-stat-period-modes"
          role="group"
          aria-label={`Tiêu chí biểu đồ ${labels.entity}`}
        >
          {[
            ['revenue', labels.amount],
            ['quantity', labels.count],
          ].map(([value, label]) => (
            <button
              key={value}
              type="button"
              className={`admin-stat-period-btn${metric === value ? ' is-active' : ''}`}
              aria-pressed={metric === value}
              onClick={() => onMetricChange(value)}
            >
              {label}
            </button>
          ))}
        </div>
      </div>
      <div className="admin-report-chart-totals">
        <div>
          <span>{labels.count}</span>
          <strong>
            {totalQuantity.toLocaleString('vi-VN')} {labels.unit}
          </strong>
        </div>
        <div>
          <span>{labels.amount}</span>
          <strong>{formatMoney(totalAmount)}</strong>
        </div>
      </div>

      {!rows.length ? (
        <p className="admin-stat-empty">Chưa có dữ liệu trong kỳ này.</p>
      ) : (
        <>
          <div className="admin-stat-chart-scroll">
            <div className="admin-report-chart-plot" role="img" aria-label={chartTitle}>
              <div className="admin-report-chart-axis" aria-hidden="true">
                {ticks.map((tick) => (
                  <span key={tick}>
                    {quantityMode ? tick.toLocaleString('vi-VN') : formatCompactMoney(tick)}
                  </span>
                ))}
              </div>
              <div
                className={`admin-hot-col-chart${columns.length > 4 ? ' is-many-periods' : ''}`}
                style={{ '--hot-group-count': columns.length }}
              >
                {columns.map((column, columnIndex) => (
                  <div className="admin-hot-col-group" key={column}>
                    <div className="admin-hot-col-bars">
                      {rows.map((item, index) => {
                        const value = Number(item[seriesKey]?.[columnIndex]) || 0;
                        const formatted = quantityMode
                          ? `${value.toLocaleString('vi-VN')} ${labels.unit}`
                          : formatMoney(value);

                        return (
                          <div
                            key={item.id ?? index}
                            className="admin-hot-col-bar"
                            style={{
                              height: `${(value / maxValue) * 100}%`,
                              backgroundColor: CHART_COLORS[index],
                            }}
                            title={`${item.name} (${column}): ${formatted}`}
                            aria-label={`${item.name} ${column}: ${formatted}`}
                          />
                        );
                      })}
                    </div>
                    <span className="admin-hot-col-label">{column}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
          <div className="admin-hot-legend" aria-label="Chú giải biểu đồ">
            {rows.map((item, index) => (
              <span key={item.id ?? index} className="admin-hot-legend-item">
                <i aria-hidden="true" style={{ backgroundColor: CHART_COLORS[index] }} />
                {item.name}
              </span>
            ))}
          </div>
        </>
      )}
    </div>
  );
}

function EntityReport({
  kind,
  matrix,
  periodMode,
  periodLabel,
  isPrinting,
  loading,
  error,
  onRetry,
  controls,
}) {
  const labels = ENTITY_REPORTS[kind];
  const Icon = labels.icon;
  const [metric, setMetric] = useState(kind === 'products' ? 'quantity' : 'revenue');
  const [selection, setSelection] = useState('');
  const sortedRows = useMemo(() => {
    const rows = [...(matrix?.[kind] || [])];
    const totalKey = metric === 'quantity' ? 'totalCount' : 'totalAmount';
    return rows.sort((a, b) => (Number(b[totalKey]) || 0) - (Number(a[totalKey]) || 0));
  }, [matrix, kind, metric]);
  const selected = sortedRows.find((row) => row.id != null && String(row.id) === selection);
  const topRows = selected && !isPrinting ? [selected] : sortedRows.slice(0, TOP_LIMIT);
  const title = `${labels.heading} ${PERIOD_MODE_LABELS[periodMode]}`;

  return (
    <section className="admin-report-split" aria-label={title}>
      <div className="admin-stat-panel admin-report-table-card">
        <div className="admin-stat-heading">
          <div>
            <h2>{title}</h2>
            <p>
              {periodLabel} · Xếp theo{' '}
              {(metric === 'quantity' ? labels.count : labels.amount).toLowerCase()}
            </p>
          </div>
          <Icon size={20} />
        </div>
        {controls}
        <ReportTableState
          loading={loading}
          error={error}
          loadingMessage={`Đang tổng hợp thống kê ${labels.entity}...`}
          onRetry={onRetry}
        />
        {!loading && !error && matrix && (
          <>
            {sortedRows.length > 0 && (
              <label className="admin-report-series-filter admin-stat-year-select">
                <span>Xem biểu đồ</span>
                <select
                  value={selected ? selection : ''}
                  onChange={(event) => setSelection(event.target.value)}
                >
                  <option value="">Tất cả (Top 5)</option>
                  {sortedRows
                    .filter((row) => row.id != null)
                    .map((row) => (
                      <option key={row.id} value={row.id}>
                        {row.name}
                      </option>
                    ))}
                </select>
              </label>
            )}
            <MatrixEntityTable
              label={title}
              entityColumn={labels.entity.toUpperCase()}
              rows={sortedRows}
              columns={matrix.columns}
              countLabel={labels.unit}
              entityLabel={labels.entity}
              showAllRows={isPrinting}
              onChartSelect={(row) => setSelection(String(row.id))}
            />
          </>
        )}
      </div>
      {!loading && !error && matrix && (
        <TopReportChart
          rows={topRows}
          columns={matrix.columns}
          periodMode={periodMode}
          labels={labels}
          metric={metric}
          onMetricChange={setMetric}
          selected={isPrinting ? null : selected}
        />
      )}
    </section>
  );
}

function MatrixEntityTable({
  label,
  entityColumn,
  rows,
  columns,
  countLabel,
  entityLabel,
  showAllRows = false,
  onChartSelect,
}) {
  const safeColumns = columns?.length ? columns : ['Q1', 'Q2', 'Q3', 'Q4'];
  return (
    <PaginatedReportTable
      label={label}
      columns={[entityColumn, ...safeColumns, 'TỔNG CỘNG']}
      rows={rows || []}
      entityLabel={entityLabel}
      showAllRows={showAllRows}
      pageSize={5}
      renderRow={(row, index) => (
        <tr key={row.id ?? `row-${index}`}>
          <td className="admin-quarterly-entity">
            <strong>{row.name || 'Không xác định'}</strong>
            {row.subLabel ? <small>{row.subLabel}</small> : null}
            {onChartSelect && row.id != null && !showAllRows && (
              <button
                type="button"
                className="admin-report-chart-link"
                aria-label={`Xem biểu đồ ${row.name}`}
                onClick={() => onChartSelect(row)}
              >
                Xem biểu đồ
              </button>
            )}
          </td>
          {safeColumns.map((col, colIndex) => (
            <td key={col}>
              <QuarterCell
                amount={row.amounts?.[colIndex] || 0}
                count={row.counts?.[colIndex] || 0}
                countLabel={countLabel}
              />
            </td>
          ))}
          <td>
            <QuarterCell
              amount={row.totalAmount || 0}
              count={row.totalCount || 0}
              countLabel={countLabel}
            />
          </td>
        </tr>
      )}
    />
  );
}

function ReportTableState({ loading, error, onRetry, loadingMessage }) {
  if (loading)
    return (
      <div className="admin-stat-message admin-quarterly-state" role="status">
        <RefreshCw size={15} className="admin-stat-spin" />
        {loadingMessage}
      </div>
    );
  if (error)
    return (
      <div className="admin-stat-error admin-quarterly-state" role="alert">
        <AlertTriangle size={16} />
        <span>{error}</span>
        <button type="button" className="hallmark-link-btn" onClick={onRetry}>
          Thử lại
        </button>
      </div>
    );
  return null;
}

function QuickLinks({ go, managerUrl }) {
  return (
    <section className="admin-stat-panel" aria-labelledby="admin-stat-quick-links">
      <div className="admin-stat-heading">
        <div>
          <h2 id="admin-stat-quick-links">Lối tắt quản trị</h2>
          <p>Mở nhanh các khu vực quản trị hệ thống.</p>
        </div>
      </div>
      <div className="admin-stat-quick-links">
        <button type="button" onClick={() => go('/admin/accounts')}>
          <ShieldCheck size={17} />
          <span>Tài khoản nội bộ</span>
          <ChevronRight size={16} />
        </button>
        <button type="button" onClick={() => go('/admin/products')}>
          <Package size={17} />
          <span>Loại sản phẩm</span>
          <ChevronRight size={16} />
        </button>
        <a href={managerUrl}>
          <Layers size={17} />
          <span>Cổng quản lý Manager</span>
          <ChevronRight size={16} />
        </a>
      </div>
      <div className="admin-stat-governance">
        <ShieldCheck size={16} />
        <span>
          Admin quản trị tài khoản và hệ thống; nghiệp vụ bán hàng, đơn hàng và kho thực hiện trong
          Manager Portal.
        </span>
      </div>
    </section>
  );
}

export default function AdminDashboard({ session, go, managerUrl }) {
  const [activeTab, setActiveTab] = useState('roles');
  const [activeReportTab, setActiveReportTab] = useState('finance');
  const [periodMode, setPeriodMode] = useState('quarter');
  const [selectedYear, setSelectedYear] = useState(CURRENT_YEAR);
  const [data, setData] = useState(null);
  const [matrixData, setMatrixData] = useState(null);
  const [currentYearProducts, setCurrentYearProducts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [matrixLoading, setMatrixLoading] = useState(true);
  const [error, setError] = useState('');
  const [matrixError, setMatrixError] = useState('');
  const [retry, setLocalRetry] = useState(0);
  const [isPrinting, setIsPrinting] = useState(false);

  useEffect(() => {
    const handleBeforePrint = () => setIsPrinting(true);
    const handleAfterPrint = () => setIsPrinting(false);
    window.addEventListener('beforeprint', handleBeforePrint);
    window.addEventListener('afterprint', handleAfterPrint);
    return () => {
      window.removeEventListener('beforeprint', handleBeforePrint);
      window.removeEventListener('afterprint', handleAfterPrint);
    };
  }, []);

  const canExportReport =
    !loading && !matrixLoading && data && matrixData && !error && !matrixError;

  const handleExportReport = () => {
    exportAdminReportToExcel({
      year: selectedYear,
      periodMode,
      detailPeriodLabel,
      reportData: data,
      matrixData,
    });
  };

  const handlePrintReport = () => {
    setIsPrinting(true);
    window.requestAnimationFrame(() => {
      window.requestAnimationFrame(() => {
        window.print();
      });
    });
  };

  const roleChartData = useMemo(() => {
    const counts = data?.charts?.roleCounts || {};
    const defs = [
      { id: 'ADMIN', label: 'Admin hệ thống', color: '#6366f1' },
      { id: 'MANAGER_SALES', label: 'Quản lý Bán hàng', color: '#0ea5e9' },
      { id: 'MANAGER_WAREHOUSE', label: 'Quản lý Kho', color: '#f59e0b' },
      { id: 'MANAGER_HR', label: 'Quản lý Nhân sự', color: '#10b981' },
      { id: 'EMPLOYEE_SALES', label: 'Nhân viên Bán hàng', color: '#38bdf8' },
      { id: 'EMPLOYEE_WAREHOUSE', label: 'Nhân viên Kiểm kho', color: '#fbbf24' },
    ];
    const knownSum = defs.reduce((sum, item) => sum + (Number(counts[item.id]) || 0), 0);
    const allSum = Object.values(counts).reduce((sum, val) => sum + (Number(val) || 0), 0);
    const otherCount = Math.max(0, allSum - knownSum);
    const rawSlices =
      otherCount > 0 ? [...defs, { id: 'OTHER', label: 'Nhân sự khác', color: '#94a3b8' }] : defs;
    const totalStaff = rawSlices.reduce(
      (sum, item) => sum + (item.id === 'OTHER' ? otherCount : Number(counts[item.id]) || 0),
      0,
    );
    const slices = rawSlices.map((item) => {
      const value = item.id === 'OTHER' ? otherCount : Number(counts[item.id]) || 0;
      const pct = totalStaff > 0 ? Math.round((value / totalStaff) * 100) : 0;
      const unitLabel = item.id.startsWith('EMPLOYEE') ? 'nhân sự' : 'vị trí';
      return {
        ...item,
        value,
        displayValue: `${value} ${unitLabel} (${pct}%)`,
      };
    });
    const managerCount =
      (Number(counts.ADMIN) || 0) +
      (Number(counts.MANAGER_SALES) || 0) +
      (Number(counts.MANAGER_WAREHOUSE) || 0) +
      (Number(counts.MANAGER_HR) || 0);
    const employeeCount = Math.max(0, totalStaff - managerCount);
    return {
      slices,
      totalNumber: totalStaff,
      centerValue: String(totalStaff),
      centerLabel: 'Nhân sự',
      unit: '',
      managerCount,
      employeeCount,
    };
  }, [data]);

  const paymentChartData = useMemo(() => {
    const payosAmount = Number(data?.charts?.paymentBreakdown?.payosAmount) || 0;
    const codAmount = Number(data?.charts?.paymentBreakdown?.codAmount) || 0;
    const totalRevenue = payosAmount + codAmount;
    return {
      slices: [
        {
          id: 'PAYOS',
          label: 'Cổng PayOS QR (Trực tuyến)',
          value: payosAmount,
          displayValue: formatVnd(payosAmount),
          color: '#6366f1',
        },
        {
          id: 'COD',
          label: 'Tiền mặt khi nhận hàng (COD)',
          value: codAmount,
          displayValue: formatVnd(codAmount),
          color: '#10b981',
        },
      ],
      totalNumber: totalRevenue,
      centerValue: formatCompactMoney(totalRevenue),
      centerLabel: 'Tổng thu',
      unit: '',
    };
  }, [data]);

  const orderChartData = useMemo(() => {
    const completed = Number(data?.charts?.orderBreakdown?.completedCount) || 0;
    const processing = Number(data?.charts?.orderBreakdown?.processingCount) || 0;
    const cancelled = Number(data?.charts?.orderBreakdown?.cancelledCount) || 0;
    const totalOrders = completed + processing + cancelled;
    return {
      slices: [
        {
          id: 'COMPLETED',
          label: 'Hoàn tất / Đã giao',
          value: completed,
          displayValue: `${completed} đơn`,
          color: '#10b981',
        },
        {
          id: 'PROCESSING',
          label: 'Đang xử lý / Đang giao',
          value: processing,
          displayValue: `${processing} đơn`,
          color: '#0284c7',
        },
        {
          id: 'CANCELLED',
          label: 'Đã hủy / Thất bại',
          value: cancelled,
          displayValue: `${cancelled} đơn`,
          color: '#f43f5e',
        },
      ],
      totalNumber: totalOrders,
      centerValue: String(totalOrders),
      centerLabel: 'Đơn hàng',
      unit: 'đơn',
    };
  }, [data]);

  const detailPeriodLabel = useMemo(() => {
    if (periodMode === 'year') return `4 năm (${selectedYear - 3}–${selectedYear})`;
    return `Năm ${selectedYear}`;
  }, [periodMode, selectedYear]);

  const currentChart = useMemo(() => {
    if (activeTab === 'payments')
      return {
        title: `Cơ cấu Doanh thu theo Kênh Thanh toán (${detailPeriodLabel})`,
        description: 'Tỷ trọng dòng tiền thực tế qua PayOS QR và tiền mặt COD trong kỳ đang chọn.',
        ...paymentChartData,
      };
    if (activeTab === 'orders')
      return {
        title: `Tỷ lệ Đơn hàng theo Trạng thái (${detailPeriodLabel})`,
        description: 'Thống kê thực tế đơn giao thành công, đang xử lý và đơn bị hủy trong kỳ.',
        ...orderChartData,
      };
    return {
      title: `Cơ cấu Tổ chức & Phân bổ Nhân sự (${roleChartData.totalNumber} nhân sự)`,
      description: `Số liệu từ hệ thống: ${roleChartData.managerCount} Quản trị viên & ${roleChartData.employeeCount} Nhân viên tác nghiệp.`,
      ...roleChartData,
    };
  }, [activeTab, roleChartData, paymentChartData, orderChartData, detailPeriodLabel]);

  const reportPath = useMemo(() => {
    const params = new URLSearchParams({ year: String(selectedYear) });
    if (periodMode === 'year') params.set('fromYear', String(selectedYear - 3));
    return `/api/admin/reports?${params.toString()}`;
  }, [selectedYear, periodMode]);
  const matrixPath = useMemo(
    () => `/api/admin/reports/matrix?mode=${periodMode}&year=${selectedYear}`,
    [periodMode, selectedYear],
  );

  useEffect(() => {
    const controller = new AbortController();
    let current = true;
    setLoading(true);
    setError('');
    setData(null);
    adminApi(reportPath, { signal: controller.signal })
      .then((report) => {
        if (current) setData(report);
      })
      .catch((failure) => {
        if (current && !controller.signal.aborted)
          setError(failure.message || 'Không tải được số liệu thống kê.');
      })
      .finally(() => {
        if (current) setLoading(false);
      });
    return () => {
      current = false;
      controller.abort();
    };
  }, [reportPath, retry]);

  useEffect(() => {
    const controller = new AbortController();
    let current = true;
    setMatrixLoading(true);
    setMatrixError('');
    setMatrixData(null);
    adminApi(matrixPath, { signal: controller.signal })
      .then((report) => {
        if (!current) return;
        setMatrixData(report);
        if (
          selectedYear === CURRENT_YEAR &&
          periodMode !== 'year' &&
          Array.isArray(report?.products)
        ) {
          setCurrentYearProducts(report.products);
        }
      })
      .catch((failure) => {
        if (current && !controller.signal.aborted)
          setMatrixError(failure.message || 'Không tải được bảng thống kê theo kỳ.');
      })
      .finally(() => {
        if (current) setMatrixLoading(false);
      });
    return () => {
      current = false;
      controller.abort();
    };
  }, [matrixPath, retry, selectedYear, periodMode]);

  useEffect(() => {
    if (selectedYear === CURRENT_YEAR && periodMode !== 'year') return undefined;
    const controller = new AbortController();
    let current = true;
    adminApi(`/api/admin/reports/matrix?mode=quarter&year=${CURRENT_YEAR}`, {
      signal: controller.signal,
    })
      .then((report) => {
        if (current && Array.isArray(report?.products)) setCurrentYearProducts(report.products);
      })
      .catch(() => {});
    return () => {
      current = false;
      controller.abort();
    };
  }, [selectedYear, periodMode, retry]);

  const trend = data?.trend || [];
  const chartBuckets = useMemo(() => {
    if (matrixLoading || matrixError || !matrixData) {
      return [];
    }
    if (matrixData?.columns?.length && matrixData?.finance) {
      return matrixData.columns.map((label, index) => ({
        label,
        income: Number(matrixData.finance.income?.[index]) || 0,
        expense: Number(matrixData.finance.expense?.[index]) || 0,
      }));
    }
    if (periodMode === 'quarter') {
      const quarters = Array.from({ length: 4 }, (_, index) => ({
        label: `Q${index + 1}`,
        income: 0,
        expense: 0,
      }));
      trend.forEach((bucket, index) => {
        const q = Math.floor(index / 3);
        if (q >= 0 && q < 4) {
          quarters[q].income += Number(bucket.income) || 0;
          quarters[q].expense += Number(bucket.expense) || 0;
        }
      });
      return quarters;
    }
    if (periodMode === 'year') {
      return [selectedYear - 3, selectedYear - 2, selectedYear - 1, selectedYear].map((y) => ({
        label: String(y),
        income: 0,
        expense: 0,
      }));
    }
    return trend;
  }, [matrixData, matrixLoading, matrixError, periodMode, trend, selectedYear]);
  const maxTrend = Math.max(
    1,
    ...chartBuckets.flatMap((bucket) => [Number(bucket.income) || 0, Number(bucket.expense) || 0]),
  );
  const availableYears = useMemo(() => {
    const years = new Set([
      CURRENT_YEAR,
      selectedYear,
      ...(data?.availableYears || []),
      ...(matrixData?.availableYears || []),
    ]);
    return [...years].filter(Boolean).sort((a, b) => b - a);
  }, [data, matrixData, selectedYear]);
  const periodLabel =
    periodMode === 'year'
      ? `4 năm (${selectedYear - 3}–${selectedYear})`
      : `Năm ${selectedYear} (${PERIOD_MODE_LABELS[periodMode]})`;
  const reportActions = (
    <AdminReportActions
      periodMode={periodMode}
      onPeriodChange={setPeriodMode}
      selectedYear={selectedYear}
      availableYears={availableYears}
      onYearChange={setSelectedYear}
      exportDisabled={!canExportReport}
      onExport={handleExportReport}
      onPrint={handlePrintReport}
    />
  );
  const handleReportTabSelection = (tab) => {
    setActiveReportTab(tab);
  };
  const handleReportTabKeyDown = (event, currentTab) => {
    const currentIndex = REPORT_TABS.findIndex(([id]) => id === currentTab);
    let nextIndex = currentIndex;
    if (event.key === 'ArrowRight') nextIndex = (currentIndex + 1) % REPORT_TABS.length;
    else if (event.key === 'ArrowLeft')
      nextIndex = (currentIndex - 1 + REPORT_TABS.length) % REPORT_TABS.length;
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
        <button
          type="button"
          className="hallmark-link-btn admin-stat-refresh"
          onClick={() => setLocalRetry((value) => value + 1)}
        >
          <RefreshCw size={14} /> Làm mới
        </button>
      </section>

      <div className="hallmark-split-grid admin-stat-overview-grid">
        <section className="hallmark-section-box" aria-label="Biểu đồ tròn thống kê Admin">
          <div className="hallmark-section-header">
            <div>
              <h3>{currentChart.title}</h3>
              <p>{currentChart.description}</p>
            </div>
            {activeTab === 'roles' ? (
              <button className="hallmark-link-btn" onClick={() => go('/admin/accounts')}>
                Quản lý
              </button>
            ) : null}
          </div>
          <div className="hallmark-tab-control" role="tablist" aria-label="Chọn sơ đồ thống kê">
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === 'roles'}
              className={`hallmark-tab-btn ${activeTab === 'roles' ? 'active' : ''}`}
              onClick={() => setActiveTab('roles')}
            >
              <Users size={14} />
              <span>Vai trò nội bộ</span>
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === 'payments'}
              className={`hallmark-tab-btn ${activeTab === 'payments' ? 'active' : ''}`}
              onClick={() => setActiveTab('payments')}
            >
              <CreditCard size={14} />
              <span>Kênh thanh toán</span>
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === 'orders'}
              className={`hallmark-tab-btn ${activeTab === 'orders' ? 'active' : ''}`}
              onClick={() => setActiveTab('orders')}
            >
              <ShoppingBag size={14} />
              <span>Trạng thái đơn</span>
            </button>
          </div>
          <MultiViewDonutChart
            slices={currentChart.slices}
            totalNumber={currentChart.totalNumber}
            centerValue={currentChart.centerValue}
            centerLabel={currentChart.centerLabel}
            unit={currentChart.unit}
          />
        </section>
        <QuickLinks go={go} managerUrl={managerUrl} />
      </div>

      <AdminReportControls
        activeReportTab={activeReportTab}
        onReportTabChange={handleReportTabSelection}
        onReportTabKeyDown={handleReportTabKeyDown}
      >
        {activeReportTab === 'finance' ? reportActions : null}
      </AdminReportControls>

      <div
        id="admin-stat-report-panel"
        className="admin-stat-report-panel"
        role="tabpanel"
        aria-labelledby={`admin-stat-report-tab-${activeReportTab}`}
        tabIndex={0}
      >
        {activeReportTab === 'finance' && (
          <>
            {loading ? (
              <div className="admin-stat-panel admin-stat-message" role="status">
                <RefreshCw size={17} className="admin-stat-spin" />
                Đang tải thống kê {periodLabel.toLowerCase()}...
              </div>
            ) : null}
            {!loading && error ? (
              <div className="admin-stat-panel admin-stat-error" role="alert">
                <AlertTriangle size={19} />
                <div>
                  <strong>Không tải được thống kê</strong>
                  <p>{error}</p>
                </div>
                <button
                  type="button"
                  className="hallmark-link-btn"
                  onClick={() => setLocalRetry((value) => value + 1)}
                >
                  Thử lại
                </button>
              </div>
            ) : null}
            {!loading && !error && data && (
              <section className="admin-stat-panel" aria-labelledby="admin-stat-income-heading">
                <div className="admin-stat-heading">
                  <div>
                    <span className="admin-stat-eyebrow">01 · TÀI CHÍNH</span>
                    <h2 id="admin-stat-income-heading">Tổng thu chi</h2>
                    <p>
                      {detailPeriodLabel} · Thu theo ngày thanh toán; chi gồm phiếu nhập hàng và
                      nguyên liệu.
                    </p>
                  </div>
                </div>
                <div className="admin-stat-summary">
                  <article className="admin-stat-metric income">
                    <div>
                      <span>Tổng thu</span>
                      <ArrowUpRight size={17} />
                    </div>
                    <strong>{formatMoney(data.summary?.totalIncome)}</strong>
                    <small>{data.summary?.paidOrdersCount || 0} đơn đã thu tiền</small>
                  </article>
                  <article className="admin-stat-metric expense">
                    <div>
                      <span>Tổng chi nhập kho</span>
                      <ArrowDownRight size={17} />
                    </div>
                    <strong>{formatMoney(data.summary?.totalExpense)}</strong>
                    <small>
                      {data.summary?.stockReceiptsCount || 0} phiếu hàng ·{' '}
                      {data.summary?.rawMaterialReceiptsCount || 0} phiếu nguyên liệu
                    </small>
                  </article>
                  <article className="admin-stat-metric balance">
                    <div>
                      <span>Chênh lệch thu chi</span>
                      <Activity size={17} />
                    </div>
                    <strong>{formatMoney(data.summary?.netBalance)}</strong>
                    <small>Tổng thu trừ chi nhập kho</small>
                  </article>
                </div>
                <ReportTableState
                  loading={matrixLoading}
                  error={matrixError}
                  loadingMessage="Đang tổng hợp thu chi theo kỳ..."
                  onRetry={() => setLocalRetry((value) => value + 1)}
                />
                {!matrixLoading && !matrixError && (
                  <div className="admin-report-split">
                    <div className="admin-stat-panel admin-report-table-card">
                      <div className="admin-stat-heading">
                        <div>
                          <h3>Thống kê hóa đơn {PERIOD_MODE_LABELS[periodMode]}</h3>
                          <p>{periodLabel}</p>
                        </div>
                      </div>
                      <MatrixFinanceTable
                        matrix={matrixData}
                        periodMode={periodMode}
                        year={selectedYear}
                      />
                    </div>
                    <div className="admin-stat-panel admin-hot-products-chart">
                      <div className="admin-report-chart-header">
                        <div>
                          <h3>Xu hướng thu chi</h3>
                          <p>{periodLabel}</p>
                        </div>
                        <div className="admin-stat-legend">
                          <span>
                            <i className="income" />
                            Thu
                          </span>
                          <span>
                            <i className="expense" />
                            Chi
                          </span>
                        </div>
                      </div>
                      <div className="admin-stat-chart-scroll">
                        <div
                          className="admin-stat-chart"
                          style={{ '--report-bucket-count': chartBuckets.length }}
                          role="img"
                          aria-label={`Xu hướng thu chi ${periodLabel}`}
                        >
                          {chartBuckets.map((bucket, index) => (
                            <div
                              className="admin-stat-bucket"
                              key={`${bucket.label}-${index}`}
                              aria-label={`${bucket.label}: thu ${formatMoney(bucket.income)}, chi ${formatMoney(bucket.expense)}`}
                            >
                              <div className="admin-stat-bars">
                                <i
                                  className="income"
                                  style={{
                                    height: `${Math.max(0, ((Number(bucket.income) || 0) / maxTrend) * 100)}%`,
                                  }}
                                />
                                <i
                                  className="expense"
                                  style={{
                                    height: `${Math.max(0, ((Number(bucket.expense) || 0) / maxTrend) * 100)}%`,
                                  }}
                                />
                              </div>
                              <span>{bucket.label}</span>
                            </div>
                          ))}
                        </div>
                      </div>
                    </div>
                  </div>
                )}
              </section>
            )}
          </>
        )}

        {ENTITY_REPORTS[activeReportTab] && (
          <EntityReport
            key={activeReportTab}
            kind={activeReportTab}
            matrix={matrixData}
            periodMode={periodMode}
            periodLabel={periodLabel}
            controls={reportActions}
            isPrinting={isPrinting}
            loading={matrixLoading}
            error={matrixError}
            onRetry={() => setLocalRetry((value) => value + 1)}
          />
        )}
      </div>

      <AdminSecurityOverview />
    </div>
  );
}

import React from 'react';
import { Download, Printer } from 'lucide-react';

export const REPORT_TABS = [
  ['finance', 'Tài chính'],
  ['products', 'Sản phẩm'],
  ['customers', 'Khách hàng'],
  ['employees', 'Nhân viên'],
];

const PERIOD_MODES = [
  ['quarter', 'Quý'],
  ['year', 'Năm'],
  ['month', 'Tháng'],
];

export default function AdminReportControls({
  activeReportTab,
  onReportTabChange,
  onReportTabKeyDown,
  periodMode,
  onPeriodChange,
  selectedYear,
  availableYears,
  onYearChange,
  exportDisabled,
  onExport,
  onPrint,
}) {
  return (
    <section className="admin-stat-panel admin-stat-report-controls" aria-label="Loại báo cáo">
      <div className="admin-stat-report-tabs-wrap">
        <span className="admin-stat-eyebrow">CHI TIẾT THEO LOẠI</span>
        <div className="admin-stat-report-tabs" role="tablist" aria-label="Chọn loại thống kê">
          {REPORT_TABS.map(([id, label]) => (
            <button
              key={id}
              id={`admin-stat-report-tab-${id}`}
              className="admin-stat-report-tab"
              type="button"
              role="tab"
              aria-controls="admin-stat-report-panel"
              aria-selected={activeReportTab === id}
              tabIndex={activeReportTab === id ? 0 : -1}
              onClick={() => onReportTabChange(id)}
              onKeyDown={(event) => onReportTabKeyDown(event, id)}
            >
              {label}
            </button>
          ))}
        </div>
      </div>
      <div className="admin-stat-period-controls">
        <div className="admin-stat-report-tabs-wrap">
          <span className="admin-stat-eyebrow">XEM THEO KỲ</span>
          <div className="admin-stat-period-modes" role="group" aria-label="Chọn kỳ thống kê">
            {PERIOD_MODES.map(([id, label]) => (
              <button
                key={id}
                type="button"
                className={`admin-stat-period-btn${periodMode === id ? ' is-active' : ''}`}
                aria-pressed={periodMode === id}
                onClick={() => onPeriodChange(id)}
              >
                {label}
              </button>
            ))}
          </div>
        </div>
        <label className="admin-stat-year-select">
          <span className="admin-stat-eyebrow">{periodMode === 'year' ? 'ĐẾN NĂM' : 'NĂM'}</span>
          <select
            aria-label="Chọn năm thống kê"
            value={selectedYear}
            onChange={(event) => onYearChange(Number(event.target.value))}
          >
            {availableYears.map((year) => (
              <option key={year} value={year}>
                {year}
              </option>
            ))}
          </select>
        </label>
        <div className="admin-stat-export-actions" aria-label="Xuất báo cáo">
          <button
            type="button"
            className="admin-stat-export-btn"
            disabled={exportDisabled}
            onClick={onExport}
          >
            <Download size={15} />
            Xuất Excel
          </button>
          <button type="button" className="admin-stat-export-btn is-print" onClick={onPrint}>
            <Printer size={15} />
            In / Xuất PDF
          </button>
        </div>
      </div>
    </section>
  );
}

import React, { useEffect, useMemo, useState } from 'react';
import { CheckCircle2, X, XCircle } from 'lucide-react';
import { adminApi } from '../../../api/api';
import { adminApi as managerApi } from '../../../api/manager-api';

function formatMoney(value) {
  return `${Number(value || 0).toLocaleString('vi-VN')} đ`;
}

export function ProductStatsPanel({ product, suppliers = [], manager = false, onClose }) {
  const [matrix, setMatrix] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [metric, setMetric] = useState('revenue');

  const supplier = suppliers.find((item) => String(item.id) === String(product.supplierId));
  const supplierName = supplier
    ? `${supplier.code} · ${supplier.name}`
    : product.supplierId
      ? `NCC #${product.supplierId}`
      : 'Chưa gán nhà cung cấp';

  useEffect(() => {
    let alive = true;
    const api = manager ? managerApi : adminApi;
    const base = manager ? '/api/manager/reports' : '/api/admin/reports';
    setLoading(true);
    setError('');
    api(`${base}/products/${product.id}/quarterly-matrix`)
      .then((result) => {
        if (alive) setMatrix(result);
      })
      .catch((failure) => {
        if (alive) setError(failure.message || 'Không tải được thống kê sản phẩm.');
      })
      .finally(() => {
        if (alive) setLoading(false);
      });
    return () => {
      alive = false;
    };
  }, [product.id, manager]);

  const { rows, totals } = useMemo(() => {
    const cells = matrix?.cells || [];
    const currentYear = new Date().getFullYear();
    const yearSet = new Set(cells.map((cell) => Number(cell.year)).filter(Boolean));
    if (yearSet.size === 0) {
      yearSet.add(currentYear - 2);
      yearSet.add(currentYear - 1);
      yearSet.add(currentYear);
    }
    const years = Array.from(yearSet).sort((a, b) => a - b);
    const byYearQuarter = new Map();
    for (const cell of cells) {
      byYearQuarter.set(`${cell.year}-${cell.quarter}`, {
        quantitySold: Number(cell.quantitySold || 0),
        totalRevenue: Number(cell.totalRevenue || 0),
      });
    }

    const totalRow = {
      q1: { quantitySold: 0, totalRevenue: 0 },
      q2: { quantitySold: 0, totalRevenue: 0 },
      q3: { quantitySold: 0, totalRevenue: 0 },
      q4: { quantitySold: 0, totalRevenue: 0 },
      tc: { quantitySold: 0, totalRevenue: 0 },
    };

    const computedRows = years.map((year) => {
      const q = {};
      let rowQty = 0;
      let rowRev = 0;
      for (const quarter of [1, 2, 3, 4]) {
        const cell = byYearQuarter.get(`${year}-${quarter}`) || {
          quantitySold: 0,
          totalRevenue: 0,
        };
        q[`q${quarter}`] = cell;
        rowQty += cell.quantitySold;
        rowRev += cell.totalRevenue;
        totalRow[`q${quarter}`].quantitySold += cell.quantitySold;
        totalRow[`q${quarter}`].totalRevenue += cell.totalRevenue;
      }
      totalRow.tc.quantitySold += rowQty;
      totalRow.tc.totalRevenue += rowRev;
      return { year, ...q, tc: { quantitySold: rowQty, totalRevenue: rowRev } };
    });

    return { rows: computedRows, totals: totalRow };
  }, [matrix]);

  const renderCell = (cell) => {
    if (metric === 'quantity') {
      return <b>{cell.quantitySold.toLocaleString('vi-VN')} sp</b>;
    }
    return (
      <>
        <b>{formatMoney(cell.totalRevenue)}</b>
        <small>{cell.quantitySold.toLocaleString('vi-VN')} sp</small>
      </>
    );
  };

  return (
    <aside className="internal-product-detail" aria-label={`Chi tiết sản phẩm ${product.name}`}>
      <div className="internal-detail-head">
        <div>
          <span className="internal-detail-code">Mã #{product.code || product.id}</span>
          <h3>{product.name}</h3>
        </div>
        <button
          type="button"
          className="internal-detail-close"
          onClick={onClose}
          aria-label="Đóng chi tiết sản phẩm"
        >
          <X size={16} />
        </button>
      </div>

      <div className="internal-detail-status-row">
        {product.active ? (
          <span className="internal-status-pill is-active">
            <CheckCircle2 size={13} /> Hoạt động
          </span>
        ) : (
          <span className="internal-status-pill is-inactive">
            <XCircle size={13} /> Ngừng hoạt động
          </span>
        )}
        <span className="internal-detail-category">{product.category || 'Chưa phân loại'}</span>
      </div>

      <div className="internal-detail-cards">
        <div>
          <span>Giá bán</span>
          <b>{formatMoney(product.price)}</b>
        </div>
        <div>
          <span>Tồn kho</span>
          <b>{Number(product.stock ?? 0).toLocaleString('vi-VN')}</b>
        </div>
        <div className="is-full">
          <span>Nhà cung cấp</span>
          <b>{supplierName}</b>
        </div>
      </div>

      <div className="internal-detail-stats-head">
        <h4>Thống kê theo Năm &amp; Quý</h4>
        <div className="internal-metric-toggle" role="group" aria-label="Chế độ hiển thị thống kê">
          <button
            type="button"
            className={metric === 'revenue' ? 'is-active' : ''}
            onClick={() => setMetric('revenue')}
          >
            Doanh thu
          </button>
          <button
            type="button"
            className={metric === 'quantity' ? 'is-active' : ''}
            onClick={() => setMetric('quantity')}
          >
            Số lượng
          </button>
        </div>
      </div>

      {loading ? (
        <p className="internal-detail-state">Đang tải thống kê...</p>
      ) : error ? (
        <p className="internal-detail-state is-error" role="alert">
          {error}
        </p>
      ) : (
        <div className="internal-stats-matrix-wrap">
          <table
            className="internal-stats-matrix"
            aria-label="Bảng thống kê sản phẩm theo năm và quý"
          >
            <thead>
              <tr>
                <th>Năm</th>
                <th>Q1</th>
                <th>Q2</th>
                <th>Q3</th>
                <th>Q4</th>
                <th>TC</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((row) => (
                <tr key={row.year}>
                  <td className="is-row-head">{row.year}</td>
                  <td>{renderCell(row.q1)}</td>
                  <td>{renderCell(row.q2)}</td>
                  <td>{renderCell(row.q3)}</td>
                  <td>{renderCell(row.q4)}</td>
                  <td className="is-total-col">{renderCell(row.tc)}</td>
                </tr>
              ))}
            </tbody>
            <tfoot>
              <tr>
                <td className="is-row-head">TC</td>
                <td>{renderCell(totals.q1)}</td>
                <td>{renderCell(totals.q2)}</td>
                <td>{renderCell(totals.q3)}</td>
                <td>{renderCell(totals.q4)}</td>
                <td className="is-total-col">{renderCell(totals.tc)}</td>
              </tr>
            </tfoot>
          </table>
        </div>
      )}
    </aside>
  );
}

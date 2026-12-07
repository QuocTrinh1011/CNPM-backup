import React, { useEffect, useState } from 'react';
import { BadgePercent, X } from 'lucide-react';
import {
  dateLabel,
  money,
  percentLabel,
  voucherDiscountLabel,
  voucherCapLabel,
} from './promotionCampaignUtils';

const DETAIL_TABS = [
  ['invoice', 'HĐ'],
  ['product', 'SP'],
  ['voucher', 'VC'],
];

export function PromotionCampaignDetails({
  detailId,
  closeDetail,
  detailLoading,
  detailError,
  detail,
  productNames,
  voucherCodes,
}) {
  const [activeTab, setActiveTab] = useState('invoice');

  useEffect(() => {
    setActiveTab('invoice');
  }, [detailId]);

  const invoiceRules = detail?.invoiceRules || [];
  const productRules = detail?.productRules || [];
  const voucherRules = detail?.voucherRules || [];
  const tabCounts = {
    invoice: invoiceRules.length,
    product: productRules.length,
    voucher: voucherRules.length,
  };

  return (
    <aside className="promotion-detail-panel" role="region" aria-label="Chi tiết chiến dịch">
      <div className="promotion-detail-head">
        <div>
          <span className="promotion-kicker">
            <BadgePercent size={15} /> CHI TIẾT CHIẾN DỊCH
          </span>
          <h3>{detail?.name || 'Đang tải chiến dịch...'}</h3>
        </div>
        <button
          type="button"
          className="manager-icon-btn"
          aria-label="Đóng chi tiết chiến dịch"
          onClick={closeDetail}
        >
          <X size={18} />
        </button>
      </div>

      {detailLoading && <p role="status">Đang tải chi tiết...</p>}
      {detailError && (
        <p className="promotion-error" role="alert">
          {detailError}
        </p>
      )}

      {detail && (
        <>
          <div className="promotion-detail-meta">
            <span>
              <small>Mã chiến dịch</small>
              <b>{detail.code}</b>
            </span>
            <span>
              <small>Thời gian</small>
              <b>
                {dateLabel(detail.startDate)} – {dateLabel(detail.endDate)}
              </b>
            </span>
          </div>

          <div className="promotion-detail-tabs" role="tablist" aria-label="Loại khuyến mãi">
            {DETAIL_TABS.map(([key, label]) => (
              <button
                key={key}
                type="button"
                role="tab"
                aria-selected={activeTab === key}
                className={`promotion-detail-tab${activeTab === key ? ' is-active' : ''}`}
                onClick={() => setActiveTab(key)}
              >
                <span>{label}</span>
                <small>{tabCounts[key]}</small>
              </button>
            ))}
          </div>

          <div className="promotion-unified-section" role="tabpanel">
            {activeTab === 'invoice' &&
              (invoiceRules.length ? (
                <div className="promotion-unified-table-wrap">
                  <table className="promotion-unified-table">
                    <thead>
                      <tr>
                        <th>Mức</th>
                        <th>Điều kiện hóa đơn</th>
                        <th>Mức giảm</th>
                        <th>Giảm tối đa</th>
                      </tr>
                    </thead>
                    <tbody>
                      {invoiceRules.map((rule, index) => (
                        <tr key={rule.id}>
                          <td>
                            <span className="promotion-type-badge is-invoice">
                              {rule.tierName || `Mức ${index + 1}`}
                            </span>
                          </td>
                          <td>Đơn từ {money(rule.minimumInvoiceAmount)}</td>
                          <td>
                            <b>{percentLabel(rule.discountPercent)}</b>
                          </td>
                          <td>
                            {rule.maxDiscountAmount == null
                              ? 'Không giới hạn'
                              : money(rule.maxDiscountAmount)}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              ) : (
                <p className="promotion-empty-note">Không có quy tắc theo hóa đơn.</p>
              ))}

            {activeTab === 'product' &&
              (productRules.length ? (
                <div className="promotion-unified-table-wrap">
                  <table className="promotion-unified-table">
                    <thead>
                      <tr>
                        <th>Sản phẩm</th>
                        <th>SL giới hạn</th>
                        <th>Mức giảm</th>
                      </tr>
                    </thead>
                    <tbody>
                      {productRules.map((rule) => (
                        <tr key={rule.id}>
                          <td>
                            {productNames.get(String(rule.productId)) ||
                              `Sản phẩm #${rule.productId}`}
                          </td>
                          <td>
                            {rule.quantityLimit != null
                              ? `${rule.quantityLimit} cái (đã dùng ${rule.usedQuantity || 0})`
                              : 'Không giới hạn'}
                          </td>
                          <td>
                            <b>{percentLabel(rule.discountPercent)}</b>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              ) : (
                <p className="promotion-empty-note">Không có quy tắc theo sản phẩm.</p>
              ))}

            {activeTab === 'voucher' &&
              (voucherRules.length ? (
                <div className="promotion-unified-table-wrap">
                  <table className="promotion-unified-table">
                    <thead>
                      <tr>
                        <th>Mã voucher</th>
                        <th>Mức giảm</th>
                        <th>Giảm tối đa</th>
                      </tr>
                    </thead>
                    <tbody>
                      {voucherRules.map((rule) => (
                        <tr key={rule.id}>
                          <td>{rule.code}</td>
                          <td>
                            <b>{voucherDiscountLabel(rule)}</b>
                          </td>
                          <td>{voucherCapLabel(rule)}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              ) : (
                <p className="promotion-empty-note">Không có quy tắc theo voucher.</p>
              ))}
          </div>
        </>
      )}
    </aside>
  );
}

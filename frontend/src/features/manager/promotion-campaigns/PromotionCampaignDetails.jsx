import React, { useMemo } from 'react';
import { BadgePercent } from 'lucide-react';
import { dateLabel, money, percentLabel } from './promotionCampaignUtils';
import { ManagerDialog } from '../ManagerKit';

export function PromotionCampaignDetails({ detailId, closeDetail, detailLoading, detailError, detail, productNames, voucherCodes }) {
  const unifiedRules = useMemo(() => {
    if (!detail) return [];
    const productRows = (detail.productRules || []).map(rule => ({
      id: `product-${rule.id}`,
      typeKey: 'product',
      typeLabel: 'Sản phẩm',
      targetLabel: productNames.get(String(rule.productId)) || `Sản phẩm #${rule.productId}`,
      discountPercent: rule.discountPercent,
    }));
    const invoiceRows = (detail.invoiceRules || []).map(rule => ({
      id: `invoice-${rule.id}`,
      typeKey: 'invoice',
      typeLabel: 'Hóa đơn',
      targetLabel: `Đơn từ ${money(rule.minimumInvoiceAmount)}`,
      discountPercent: rule.discountPercent,
    }));
    const voucherRows = (detail.voucherRules || []).map(rule => ({
      id: `voucher-${rule.id}`,
      typeKey: 'voucher',
      typeLabel: 'Voucher',
      targetLabel: voucherCodes.get(String(rule.voucherId)) || `Voucher #${rule.voucherId}`,
      discountPercent: rule.discountPercent,
    }));
    return [...productRows, ...invoiceRows, ...voucherRows];
  }, [detail, productNames, voucherCodes]);

  return (
    <ManagerDialog
      open={detailId !== null}
      onClose={closeDetail}
      title={detail?.name || 'Thông tin chiến dịch'}
      size="lg"
    >
      <span className="promotion-kicker"><BadgePercent size={15} /> CHI TIẾT CHIẾN DỊCH</span>
      {detailLoading && <p role="status">Đang tải chi tiết...</p>}
      {detailError && <p className="promotion-error" role="alert">{detailError}</p>}
      {detail && <>
        <div className="promotion-detail-meta"><span><small>Mã chiến dịch</small><b>{detail.code}</b></span><span><small>Thời gian</small><b>{dateLabel(detail.startDate)} – {dateLabel(detail.endDate)}</b></span></div>
        <div className="promotion-unified-section">
          <h4>Danh sách chi tiết khuyến mãi ({unifiedRules.length})</h4>
          {unifiedRules.length ? (
            <div className="promotion-unified-table-wrap">
              <table className="promotion-unified-table">
                <thead>
                  <tr>
                    <th>Loại áp dụng</th>
                    <th>Đối tượng / Điều kiện</th>
                    <th>Mức giảm</th>
                  </tr>
                </thead>
                <tbody>
                  {unifiedRules.map(rule => (
                    <tr key={rule.id}>
                      <td><span className={`promotion-type-badge is-${rule.typeKey}`}>{rule.typeLabel}</span></td>
                      <td>{rule.targetLabel}</td>
                      <td><b>{percentLabel(rule.discountPercent)}</b></td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : (
            <p className="promotion-empty-note">Chiến dịch này chưa có chi tiết khuyến mãi.</p>
          )}
        </div>
      </>}
    </ManagerDialog>
  );
}

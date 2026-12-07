import React, { useEffect, useState } from 'react';
import { Pencil } from 'lucide-react';
import { adminApi, adminEndpoints } from '../../api/manager-api';
import { money, percentLabel, readAllPages } from '../../shared/utils/promotion-utils';

export default function CampaignPromotionRules({ kind, products, revision, onEdit }) {
  const [open, setOpen] = useState(false);
  const [campaigns, setCampaigns] = useState([]);
  const [campaignId, setCampaignId] = useState('');
  const [detail, setDetail] = useState(null);
  const [listError, setListError] = useState('');
  const [detailError, setDetailError] = useState('');
  const [loading, setLoading] = useState(false);
  const invoice = kind === 'invoice';

  useEffect(() => {
    if (!open) return;
    const controller = new AbortController();
    setListError('');
    readAllPages((page) =>
      adminApi(adminEndpoints.promotions({ page, size: 100 }), { signal: controller.signal }),
    )
      .then((items) => {
        if (!controller.signal.aborted) setCampaigns(items);
      })
      .catch((error) => {
        if (!controller.signal.aborted) setListError(error.message);
      });
    return () => controller.abort();
  }, [open]);

  useEffect(() => {
    if (!open || !campaignId) return;
    const controller = new AbortController();
    setLoading(true);
    setDetail(null);
    setDetailError('');
    adminApi(adminEndpoints.promotion(campaignId), { signal: controller.signal })
      .then((item) => {
        if (!controller.signal.aborted) setDetail(item);
      })
      .catch((error) => {
        if (!controller.signal.aborted) setDetailError(error.message);
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoading(false);
      });
    return () => controller.abort();
  }, [open, campaignId, revision]);

  const rules = (invoice ? detail?.invoiceRules : detail?.productRules) ?? [];
  const matchingCampaigns = campaigns.filter(
    (item) => (invoice ? item.invoiceRuleCount : item.productRuleCount) > 0,
  );
  const productNames = new Map(products.map((item) => [item.id, item.name]));

  return (
    <details
      className="admin-promotion-products"
      onToggle={(event) => setOpen(event.currentTarget.open)}
    >
      <summary>Sửa quy tắc đã gắn vào chiến dịch</summary>
      {open && (
        <>
          <div className="admin-promotion-filters">
            <label>
              Chiến dịch
              <select
                value={campaignId}
                onChange={(event) => {
                  setDetail(null);
                  setCampaignId(event.target.value);
                }}
              >
                <option value="">Chọn chiến dịch</option>
                {matchingCampaigns.map((item) => (
                  <option key={item.id} value={item.id}>
                    {item.name} ({item.code})
                  </option>
                ))}
              </select>
            </label>
          </div>
          {(listError || (campaignId && detailError)) && (
            <p role="alert">{listError || detailError}</p>
          )}
          {campaignId && loading && <p role="status">Đang tải quy tắc...</p>}
          {detail && rules.length === 0 && <p>Chiến dịch chưa có quy tắc phù hợp.</p>}
          {rules.length > 0 && (
            <div className="admin-voucher-table">
              <table>
                <thead>
                  <tr>
                    <th>{invoice ? 'Mức hóa đơn' : 'Sản phẩm'}</th>
                    <th>Giảm (%)</th>
                    <th>{invoice ? 'Giảm tối đa' : 'Số lượng giới hạn'}</th>
                    <th>Thao tác</th>
                  </tr>
                </thead>
                <tbody>
                  {rules.map((rule) => (
                    <tr key={rule.id}>
                      <td data-label={invoice ? 'Mức hóa đơn' : 'Sản phẩm'}>
                        {invoice ? (
                          <>
                            <strong>{rule.tierName}</strong>
                            <small>Đơn từ {money(rule.minimumInvoiceAmount)}</small>
                          </>
                        ) : (
                          <strong>
                            {productNames.get(rule.productId) || `Sản phẩm #${rule.productId}`}
                          </strong>
                        )}
                      </td>
                      <td data-label="Giảm (%)">{percentLabel(rule.discountPercent)}</td>
                      <td data-label={invoice ? 'Giảm tối đa' : 'Số lượng giới hạn'}>
                        {invoice
                          ? rule.maxDiscountAmount == null
                            ? 'Không giới hạn'
                            : money(rule.maxDiscountAmount)
                          : rule.quantityLimit == null
                            ? 'Không giới hạn'
                            : `${rule.quantityLimit} cái`}
                      </td>
                      <td data-label="Thao tác">
                        <button
                          type="button"
                          className="admin-action"
                          onClick={() => onEdit(detail.id, rule)}
                        >
                          <Pencil size={15} /> Sửa
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </>
      )}
    </details>
  );
}

export const PAGE_SIZE = 10;
export const money = value => new Intl.NumberFormat('vi-VN', { style: 'currency', currency: 'VND', maximumFractionDigits: 2 }).format(Number(value || 0));
export const dateLabel = value => {
  if (!value) return '—';
  const [year, month, day] = String(value).slice(0, 10).split('-');
  return year && month && day ? `${day}/${month}/${year}` : value;
};
export const percentLabel = value => `${Number(value || 0).toLocaleString('vi-VN', { maximumFractionDigits: 2 })}%`;
export const blankCampaign = () => ({ code: '', name: '', startDate: '', endDate: '', productRules: [], invoiceRules: [], voucherRules: [] });
export const campaignForm = campaign => ({
  code: campaign.code || '',
  name: campaign.name || '',
  startDate: campaign.startDate || '',
  endDate: campaign.endDate || '',
  productRules: (campaign.productRules || []).map(rule => ({ ...rule, productId: String(rule.productId) })),
  invoiceRules: (campaign.invoiceRules || []).map(rule => ({ ...rule, maxDiscountAmount: rule.maxDiscountAmount ?? '' })),
  voucherRules: (campaign.voucherRules || []).map(rule => ({ ...rule, voucherId: String(rule.voucherId) })),
});
export async function readAllPages(loadPage) {
  const first = await loadPage(0);
  const records = [...(first.content || [])];
  for (let page = 1; page < (first.totalPages || 0); page += 1) {
    const next = await loadPage(page);
    records.push(...(next.content || []));
  }
  return records;
}

export const voucherDiscountLabel = voucher =>
  voucher.discountType === 'PERCENTAGE' ? percentLabel(voucher.discountValue) : money(voucher.discountValue);

export const voucherCapLabel = voucher => {
  const cap = voucher.discountType === 'FIXED_AMOUNT' ? voucher.discountValue : voucher.maxDiscountAmount;
  return cap == null ? 'Không giới hạn' : money(cap);
};

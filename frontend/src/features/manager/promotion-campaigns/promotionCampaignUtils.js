export {
  dateLabel,
  money,
  percentLabel,
  readAllPages,
  voucherCapLabel,
  voucherDiscountLabel,
} from '../../../shared/utils/promotion-utils';

export const PAGE_SIZE = 10;
export const blankCampaign = () => ({
  code: '',
  name: '',
  startDate: '',
  endDate: '',
  productRules: [],
  invoiceRules: [],
  voucherRules: [],
});
export const campaignForm = (campaign) => ({
  code: campaign.code || '',
  name: campaign.name || '',
  startDate: campaign.startDate || '',
  endDate: campaign.endDate || '',
  productRules: (campaign.productRules || []).map((rule) => ({
    ...rule,
    productId: String(rule.productId),
  })),
  invoiceRules: (campaign.invoiceRules || []).map((rule) => ({
    ...rule,
    maxDiscountAmount: rule.maxDiscountAmount ?? '',
  })),
  voucherRules: (campaign.voucherRules || []).map((rule) => ({
    ...rule,
    voucherId: String(rule.voucherId),
  })),
});

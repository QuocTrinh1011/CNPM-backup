import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { adminApi, adminEndpoints } from '../../../api/manager-api';
import { PAGE_SIZE, blankCampaign, campaignForm, readAllPages } from './promotionCampaignUtils';

export function usePromotionCampaigns() {
  const [campaigns, setCampaigns] = useState([]);
  const [page, setPage] = useState(0);
  const [totalPages, setTotalPages] = useState(0);
  const [searchText, setSearchText] = useState('');
  const [search, setSearch] = useState('');
  const [revision, setRevision] = useState(0);
  const [listLoading, setListLoading] = useState(true);
  const [listError, setListError] = useState('');
  const [notice, setNotice] = useState('');
  const [products, setProducts] = useState([]);
  const [vouchers, setVouchers] = useState([]);
  const [invoicePresets, setInvoicePresets] = useState([]);
  const [productPresets, setProductPresets] = useState([]);
  const [optionsLoading, setOptionsLoading] = useState(true);
  const [optionsError, setOptionsError] = useState('');
  const [editor, setEditor] = useState(null);
  const [editingId, setEditingId] = useState(null);
  const [formError, setFormError] = useState('');
  const [saving, setSaving] = useState(false);
  const [detailId, setDetailId] = useState(null);
  const [detail, setDetail] = useState(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [detailError, setDetailError] = useState('');
  const saveLock = useRef(false);
  const detailRequest = useRef(0);

  const closeDetail = useCallback(() => {
    detailRequest.current += 1;
    setDetailId(null);
    setDetail(null);
    setDetailLoading(false);
    setDetailError('');
  }, []);

  useEffect(() => {
    const controller = new AbortController();
    setListLoading(true);
    setListError('');
    adminApi(adminEndpoints.promotions({ search, page, size: PAGE_SIZE }), {
      signal: controller.signal,
    })
      .then((result) => {
        setCampaigns(result.content || []);
        setTotalPages(result.totalPages || 0);
        if ((result.totalPages || 0) > 0 && page >= result.totalPages)
          setPage(result.totalPages - 1);
      })
      .catch((error) => {
        if (error.name !== 'AbortError') setListError(error.message);
      })
      .finally(() => {
        if (!controller.signal.aborted) setListLoading(false);
      });
    return () => controller.abort();
  }, [page, search, revision]);

  useEffect(() => {
    let active = true;
    Promise.allSettled([
      readAllPages((page) => adminApi(adminEndpoints.products({ page, size: 100, active: 'ALL' }))),
      readAllPages((page) => adminApi(`/api/manager/vouchers?page=${page}&size=100`)),
      adminApi(adminEndpoints.promotionLibrary()),
    ])
      .then(([productResult, voucherResult, libraryResult]) => {
        if (!active) return;
        const failures = [];
        if (productResult.status === 'fulfilled') setProducts(productResult.value);
        else failures.push(`Không tải được danh sách sản phẩm: ${productResult.reason.message}`);
        if (voucherResult.status === 'fulfilled') setVouchers(voucherResult.value);
        else failures.push(`Không tải được danh sách voucher: ${voucherResult.reason.message}`);
        if (libraryResult.status === 'fulfilled' && libraryResult.value) {
          setInvoicePresets(libraryResult.value.invoicePresets || []);
          setProductPresets(libraryResult.value.productPresets || []);
        }
        setOptionsError(failures.join(' '));
      })
      .finally(() => {
        if (active) setOptionsLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  useEffect(
    () => () => {
      detailRequest.current += 1;
    },
    [],
  );

  const productNames = useMemo(
    () => new Map(products.map((product) => [String(product.id), product.name])),
    [products],
  );

  const searchCampaigns = (event) => {
    event.preventDefault();
    setPage(0);
    setSearch(searchText.trim());
  };

  const closeEditor = () => {
    setEditor(null);
    setEditingId(null);
  };

  const openCreate = () => {
    closeDetail();
    setFormError('');
    setEditingId(null);
    setEditor(blankCampaign());
  };

  const openEdit = async (id) => {
    closeDetail();
    const requestId = detailRequest.current;
    closeEditor();
    setFormError('');
    setListError('');
    setEditingId(id);
    setEditor(null);
    try {
      const result = await adminApi(adminEndpoints.promotion(id));
      if (requestId === detailRequest.current) setEditor(campaignForm(result));
    } catch (error) {
      if (requestId !== detailRequest.current) return;
      setEditingId(null);
      setListError(error.message);
    }
  };

  const openDetail = async (id) => {
    closeEditor();
    const requestId = detailRequest.current + 1;
    detailRequest.current = requestId;
    setDetailId(id);
    setDetail(null);
    setDetailError('');
    setDetailLoading(true);
    try {
      const result = await adminApi(adminEndpoints.promotion(id));
      if (requestId === detailRequest.current) setDetail(result);
    } catch (error) {
      if (requestId === detailRequest.current) setDetailError(error.message);
    } finally {
      if (requestId === detailRequest.current) setDetailLoading(false);
    }
  };

  const saveCampaign = async (event) => {
    event.preventDefault();
    if (saveLock.current) return;
    saveLock.current = true;
    setSaving(true);
    setFormError('');
    setNotice('');
    const payload = {
      code: editor.code.trim().toUpperCase(),
      name: editor.name.trim(),
      startDate: editor.startDate,
      endDate: editor.endDate,
      productRules: editor.productRules.map((rule) => ({
        productId: Number(rule.productId),
        discountPercent: Number(rule.discountPercent),
        quantityLimit:
          rule.quantityLimit === '' || rule.quantityLimit == null
            ? null
            : Number(rule.quantityLimit),
      })),
      invoiceRules: editor.invoiceRules.map((rule, index) => ({
        tierName: rule.tierName?.trim() || `Mức ${index + 1}`,
        minimumInvoiceAmount: Number(rule.minimumInvoiceAmount),
        maxDiscountAmount: rule.maxDiscountAmount ? Number(rule.maxDiscountAmount) : null,
        discountPercent: Number(rule.discountPercent),
      })),
      voucherRules: editor.voucherRules.map((rule) => ({ voucherId: Number(rule.voucherId) })),
    };
    try {
      const editing = editingId !== null;
      await adminApi(
        editing ? adminEndpoints.updatePromotion(editingId) : adminEndpoints.createPromotion(),
        {
          method: editing ? 'PUT' : 'POST',
          body: payload,
        },
      );
      closeEditor();
      setNotice(editing ? 'Đã cập nhật thông tin chiến dịch.' : 'Đã tạo chiến dịch khuyến mãi.');
      setRevision((value) => value + 1);
    } catch (error) {
      setFormError(error.message);
    } finally {
      saveLock.current = false;
      setSaving(false);
    }
  };

  const currentPage = totalPages === 0 ? 0 : Math.min(page, totalPages - 1);
  return {
    campaigns,
    page,
    setPage,
    totalPages,
    searchText,
    setSearchText,
    search,
    listLoading,
    listError,
    setListError,
    notice,
    products,
    vouchers,
    invoicePresets,
    productPresets,
    optionsLoading,
    optionsError,
    editor,
    setEditor,
    editingId,
    closeEditor,
    formError,
    saving,
    detailId,
    detail,
    detailLoading,
    detailError,
    closeDetail,
    productNames,
    searchCampaigns,
    openCreate,
    openEdit,
    openDetail,
    saveCampaign,
    currentPage,
  };
}

import React, { useCallback, useEffect, useRef, useState } from "react";
import { Plus, TicketPercent, Pencil, Power, Search, Trash2, X } from "lucide-react";
import { adminApi, adminEndpoints } from "../../api/manager-api";
import { useManagerList } from "../../shared/hooks/useManagerResource";
import "./admin-vouchers.css";

const PROMOTION_TYPES = [
  ["invoice", "Hóa đơn"],
  ["product", "Sản phẩm"],
  ["voucher", "Voucher"],
];
const SALE_PRODUCTS_PAGE_SIZE = 20;

const labels = { ACTIVE: "Đang áp dụng", SCHEDULED: "Sắp bắt đầu", EXPIRED: "Đã hết hạn", EXHAUSTED: "Hết lượt", DISABLED: "Đã tắt" };
const money = value => Number(value || 0).toLocaleString("vi-VN") + " đ";
const campaignDate = value => value ? new Date(`${value}T00:00:00`).toLocaleDateString("vi-VN") : "";
const empty = () => ({ code: "", description: "", discountType: "PERCENTAGE", discountValue: "", minOrderAmount: "0", maxDiscountAmount: "", usageLimit: "", perCustomerLimit: "1", startsAt: "", expiresAt: "", active: true });
const localDate = value => {
  if (!value) return "";
  const date = new Date(value);
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 16);
};
const displayDate = value => value ? new Date(value).toLocaleString("vi-VN") : "Không giới hạn";

export default function AdminVouchers() {
  const [promoType, setPromoType] = useState("voucher");
  const [library, setLibrary] = useState({ loading: false, error: "", invoicePresets: [], productPresets: [], products: [], catalogSaleProducts: [], currentCampaignProductOffers: [] });
  const [catalogSalePage, setCatalogSalePage] = useState(0);
  const [presetForm, setPresetForm] = useState(null);
  const [presetBusy, setPresetBusy] = useState(false);
  const [presetError, setPresetError] = useState("");
  const [page, setPage] = useState(0), [search, setSearch] = useState(""), [query, setQuery] = useState(""), [state, setState] = useState("");
  const [actionError, setError] = useState(""), [revision, setRevision] = useState(0);
  const [form, setForm] = useState(null), [editing, setEditing] = useState(null), [busy, setBusy] = useState(false), [formError, setFormError] = useState(""), [notice, setNotice] = useState("");
  const lock = useRef(false);
  const endpoint = useCallback(() => "/api/manager/vouchers?" +
    new URLSearchParams({ page, size: 10, search: query, state }), [page, query, state, revision]); // eslint-disable-line react-hooks/exhaustive-deps -- revision deliberately changes callback identity so useManagerList reloads after mutations.
  const { data, loading, error: loadError } = useManagerList(endpoint);
  const error = actionError || loadError;
  const catalogSalePageCount = Math.max(1, Math.ceil(library.catalogSaleProducts.length / SALE_PRODUCTS_PAGE_SIZE));
  const currentCatalogSalePage = Math.min(catalogSalePage, catalogSalePageCount - 1);
  const visibleCatalogSaleProducts = library.catalogSaleProducts.slice(
    currentCatalogSalePage * SALE_PRODUCTS_PAGE_SIZE,
    (currentCatalogSalePage + 1) * SALE_PRODUCTS_PAGE_SIZE,
  );

  const loadLibrary = useCallback(() => {
    let alive = true;
    setLibrary(current => ({ ...current, loading: true, error: "" }));
    Promise.all([
      adminApi(adminEndpoints.promotionLibrary()),
      adminApi(adminEndpoints.products({ page: 0, size: 100, active: "ALL" })),
    ])
      .then(([lib, productPage]) => {
        if (!alive) return;
        setLibrary({
          loading: false,
          error: "",
          invoicePresets: lib?.invoicePresets || [],
          productPresets: lib?.productPresets || [],
          catalogSaleProducts: lib?.catalogSaleProducts || [],
          currentCampaignProductOffers: lib?.currentCampaignProductOffers || [],
          products: productPage?.content || [],
        });
        setCatalogSalePage(0);
      })
      .catch(err => {
        if (alive) setLibrary(current => ({ ...current, loading: false, error: err.message || "Không tải được thư viện khuyến mãi." }));
      });
    return () => { alive = false; };
  }, []);

  useEffect(() => {
    if (promoType === "voucher") return undefined;
    return loadLibrary();
  }, [promoType, revision, loadLibrary]);

  const savePreset = async event => {
    event.preventDefault();
    if (presetBusy || !presetForm) return;
    setPresetBusy(true);
    setPresetError("");
    try {
      if (presetForm.kind === "invoice") {
        const body = {
          tierName: presetForm.tierName.trim(),
          minimumInvoiceAmount: Number(presetForm.minimumInvoiceAmount),
          discountPercent: Number(presetForm.discountPercent),
          active: presetForm.active,
        };
        const url = presetForm.id ? adminEndpoints.updateInvoicePreset(presetForm.id) : adminEndpoints.createInvoicePreset();
        await adminApi(url, { method: presetForm.id ? "PATCH" : "POST", body });
        setNotice("Đã lưu mức khuyến mãi hóa đơn.");
      } else {
        const body = {
          productId: Number(presetForm.productId),
          discountPercent: Number(presetForm.discountPercent),
          quantityLimit: presetForm.quantityLimit === "" ? null : Number(presetForm.quantityLimit),
          active: presetForm.active,
        };
        const url = presetForm.id ? adminEndpoints.updateProductPreset(presetForm.id) : adminEndpoints.createProductPreset();
        await adminApi(url, { method: presetForm.id ? "PATCH" : "POST", body });
        setNotice("Đã lưu khuyến mãi sản phẩm.");
      }
      setPresetForm(null);
      setRevision(v => v + 1);
    } catch (err) {
      setPresetError(err.message || "Không thể lưu khuyến mãi.");
    } finally {
      setPresetBusy(false);
    }
  };

  const togglePreset = async (kind, item) => {
    setError("");
    setNotice("");
    try {
      const url = kind === "invoice" ? adminEndpoints.updateInvoicePreset(item.id) : adminEndpoints.updateProductPreset(item.id);
      await adminApi(url, { method: "PATCH", body: { active: !item.active } });
      setNotice(item.active ? "Đã tắt khuyến mãi." : "Đã bật khuyến mãi.");
      setRevision(v => v + 1);
    } catch (err) {
      setError(err.message);
    }
  };

  const deletePreset = async (kind, item) => {
    setError("");
    setNotice("");
    try {
      const url = kind === "invoice" ? adminEndpoints.deleteInvoicePreset(item.id) : adminEndpoints.deleteProductPreset(item.id);
      await adminApi(url, { method: "DELETE" });
      setNotice("Đã xóa khuyến mãi.");
      setRevision(v => v + 1);
    } catch (err) {
      setError(err.message);
    }
  };
  useEffect(() => {
    if (!form) return;
    const handleKeyDown = e => {
      if (e.key === "Escape" && !busy) {
        setForm(null);
      }
    };
    window.addEventListener("keydown", handleKeyDown);
    return () => window.removeEventListener("keydown", handleKeyDown);
  }, [form, busy]);

  const start = voucher => {
    setEditing(voucher || null); setFormError(""); setNotice("");
    setForm(voucher ? { ...empty(), ...voucher, maxDiscountAmount: voucher.maxDiscountAmount ?? "", usageLimit: voucher.usageLimit ?? "", perCustomerLimit: voucher.perCustomerLimit ?? "", startsAt: localDate(voucher.startsAt), expiresAt: localDate(voucher.expiresAt) } : empty());
  };
  const change = (key, value) => setForm(current => ({ ...current, [key]: value }));
  const save = async event => {
    event.preventDefault(); if (lock.current) return;
    lock.current = true; setBusy(true); setFormError("");
    try {
      const payload = { code: form.code.trim().toUpperCase(), description: form.description, discountType: form.discountType, discountValue: Number(form.discountValue), minOrderAmount: Number(form.minOrderAmount), maxDiscountAmount: form.discountType === "PERCENTAGE" && form.maxDiscountAmount !== "" ? Number(form.maxDiscountAmount) : null, usageLimit: form.usageLimit === "" ? null : Number(form.usageLimit), startsAt: form.startsAt ? new Date(form.startsAt).toISOString() : null, expiresAt: form.expiresAt ? new Date(form.expiresAt).toISOString() : null, perCustomerLimit: form.perCustomerLimit === "" ? null : Number(form.perCustomerLimit), active: form.active };
      await adminApi("/api/manager/vouchers" + (editing ? "/" + editing.id : ""), { method: editing ? "PATCH" : "POST", body: payload });
      setForm(null); setNotice("Đã lưu mã giảm giá."); setRevision(value => value + 1);
    } catch (err) { setFormError(err.message); }
    finally { lock.current = false; setBusy(false); }
  };
  const toggle = async voucher => {
    if (lock.current) return;
    lock.current = true; setBusy(true); setNotice(""); setError("");
    try { await adminApi("/api/manager/vouchers/" + voucher.id, { method: "PATCH", body: { active: !voucher.active } }); setRevision(value => value + 1); setNotice(voucher.active ? "Đã tắt mã giảm giá." : "Đã bật mã giảm giá."); }
    catch (err) { setError(err.message); }
    finally { lock.current = false; setBusy(false); }
  };
  return <section className="admin-panel admin-vouchers">
    <div className="admin-voucher-heading">
      <div>
        <h2><TicketPercent size={22} /> Khuyến mãi</h2>
        <p>Quản lý 3 hình thức khuyến mãi: Hóa đơn (theo mức), Sản phẩm (theo số lượng giới hạn) và Voucher.</p>
      </div>
      {promoType === "voucher" ? (
        <button className="admin-primary" disabled={busy} onClick={() => start(null)}><Plus size={16} /> Tạo mã</button>
      ) : promoType === "invoice" ? (
        <button className="admin-primary" onClick={() => { setPresetError(""); setPresetForm({ kind: "invoice", id: null, tierName: `Mức ${library.invoicePresets.length + 1}`, minimumInvoiceAmount: "", discountPercent: "", active: true }); }}><Plus size={16} /> Thêm mức hóa đơn</button>
      ) : (
        <button className="admin-primary" onClick={() => { setPresetError(""); setPresetForm({ kind: "product", id: null, productId: "", discountPercent: "", quantityLimit: "", active: true }); }}><Plus size={16} /> Thêm KM sản phẩm</button>
      )}
    </div>
    <div className="admin-promo-type-tabs" role="tablist" aria-label="3 hình thức khuyến mãi">
      {PROMOTION_TYPES.map(([key, label]) => (
        <button
          key={key}
          type="button"
          role="tab"
          aria-selected={promoType === key}
          className={`admin-promo-type-tab${promoType === key ? " is-active" : ""}`}
          onClick={() => setPromoType(key)}
        >
          {label}
        </button>
      ))}
    </div>
    {notice && <p role="status">{notice}</p>}
    {form && (
      <div className="admin-dialog-backdrop" onClick={() => !busy && setForm(null)}>
        <div
          className="admin-dialog admin-voucher-dialog"
          role="dialog"
          aria-modal="true"
          aria-labelledby="voucher-dialog-title"
          onClick={e => e.stopPropagation()}
        >
          <div className="admin-dialog-header">
            <div className="admin-dialog-header-title">
              <TicketPercent size={20} className="admin-dialog-icon" />
              <h2 id="voucher-dialog-title">{editing ? "Chỉnh sửa mã " + editing.code : "Tạo mã giảm giá mới"}</h2>
            </div>
            <button
              type="button"
              className="admin-dialog-close"
              aria-label="Đóng"
              disabled={busy}
              onClick={() => setForm(null)}
            >
              <X size={18} />
            </button>
          </div>
          {formError && <p role="alert" className="admin-voucher-error">{formError}</p>}
          <form className="admin-voucher-editor-form" onSubmit={save}>
            <fieldset disabled={busy}>
              <div className="admin-voucher-fields">
                <label>
                  Mã giảm giá
                  <input
                    required
                    maxLength={40}
                    pattern="[A-Za-z0-9_-]{1,40}"
                    disabled={!!editing}
                    value={form.code}
                    onChange={e => change("code", e.target.value.toUpperCase())}
                    placeholder="VD: SHOP10"
                  />
                </label>
                <label>
                  Loại giảm
                  <select value={form.discountType} onChange={e => change("discountType", e.target.value)}>
                    <option value="PERCENTAGE">Theo phần trăm (%)</option>
                    <option value="FIXED_AMOUNT">Số tiền cố định (đ)</option>
                  </select>
                </label>
                <label>
                  Giá trị giảm
                  <input
                    required
                    type="number"
                    min={form.discountType === "PERCENTAGE" ? "0.01" : "1"}
                    max={form.discountType === "PERCENTAGE" ? 100 : 9999999999}
                    step={form.discountType === "PERCENTAGE" ? "0.01" : "1"}
                    value={form.discountValue}
                    onChange={e => change("discountValue", e.target.value)}
                  />
                </label>
                <label>
                  Đơn tối thiểu (đ)
                  <input
                    required
                    type="number"
                    min="0"
                    max="9999999999"
                    step="1"
                    value={form.minOrderAmount}
                    onChange={e => change("minOrderAmount", e.target.value)}
                  />
                </label>
                {form.discountType === "PERCENTAGE" && (
                  <label>
                    Giảm tối đa (đ)
                    <input
                      type="number"
                      min="1"
                      max="9999999999"
                      step="1"
                      placeholder="Không giới hạn"
                      value={form.maxDiscountAmount}
                      onChange={e => change("maxDiscountAmount", e.target.value)}
                    />
                  </label>
                )}
                <label>
                  Tổng lượt sử dụng
                  <input
                    type="number"
                    min={Math.max(1, editing?.usedCount || 0)}
                    max="2147483647"
                    step="1"
                    placeholder="Không giới hạn"
                    value={form.usageLimit}
                    onChange={e => change("usageLimit", e.target.value)}
                  />
                </label>
                <label>
                  Tối đa mỗi khách
                  <input type="number" min="1" max="2147483647" step="1" placeholder="Không giới hạn" value={form.perCustomerLimit} onChange={e=>change('perCustomerLimit',e.target.value)}/>
                </label>
                {editing&&editing.usedCount>0&&form.perCustomerLimit!==''&&(editing.perCustomerLimit==null||Number(form.perCustomerLimit)<editing.perCustomerLimit)&&<p role="status">Giảm giới hạn chỉ áp dụng cho lượt đặt mới. Khách đã dùng đến/vượt giới hạn mới không dùng thêm được; đơn đã tạo giữ nguyên.</p>}
                <label>
                  Bắt đầu (giờ địa phương)
                  <input
                    type="datetime-local"
                    value={form.startsAt}
                    onChange={e => change("startsAt", e.target.value)}
                  />
                </label>
                <label>
                  Kết thúc (giờ địa phương)
                  <input
                    type="datetime-local"
                    value={form.expiresAt}
                    onChange={e => change("expiresAt", e.target.value)}
                  />
                </label>
                <label className="admin-voucher-description">
                  Mô tả
                  <textarea
                    maxLength={1000}
                    rows={2}
                    value={form.description || ""}
                    onChange={e => change("description", e.target.value)}
                    placeholder="Mô tả ưu đãi..."
                  />
                </label>
              </div>
              <label className="admin-voucher-check">
                <input
                  type="checkbox"
                  checked={form.active}
                  onChange={e => change("active", e.target.checked)}
                />
                Bật áp dụng khi đủ điều kiện
              </label>
              <div className="admin-dialog-actions admin-voucher-actions">
                <button
                  type="button"
                  className="admin-dialog-cancel"
                  disabled={busy}
                  onClick={() => setForm(null)}
                >
                  <X size={16} /> Đóng
                </button>
                <button type="submit" className="admin-primary" disabled={busy}>
                  {busy ? "Đang lưu..." : "Lưu mã"}
                </button>
              </div>
            </fieldset>
          </form>
        </div>
      </div>
    )}
    {presetForm && (
      <div className="admin-dialog-backdrop" onClick={() => !presetBusy && setPresetForm(null)}>
        <div className="admin-dialog admin-voucher-dialog" role="dialog" aria-modal="true" onClick={e => e.stopPropagation()}>
          <div className="admin-dialog-header">
            <div className="admin-dialog-header-title">
              <TicketPercent size={20} className="admin-dialog-icon" />
              <h2>{presetForm.kind === "invoice" ? (presetForm.id ? "Sửa mức khuyến mãi hóa đơn" : "Thêm mức khuyến mãi hóa đơn") : (presetForm.id ? "Sửa khuyến mãi sản phẩm" : "Thêm khuyến mãi sản phẩm")}</h2>
            </div>
            <button type="button" className="admin-dialog-close" aria-label="Đóng" disabled={presetBusy} onClick={() => setPresetForm(null)}><X size={18} /></button>
          </div>
          {presetError && <p role="alert" className="admin-voucher-error">{presetError}</p>}
          <form className="admin-voucher-editor-form" onSubmit={savePreset}>
            <fieldset disabled={presetBusy}>
              <div className="admin-voucher-fields">
                {presetForm.kind === "invoice" ? <>
                  <label>Tên mức<input required maxLength={60} value={presetForm.tierName} onChange={e => setPresetForm(c => ({ ...c, tierName: e.target.value }))} placeholder="VD: Mức 1" /></label>
                  <label>Hóa đơn tối thiểu (đ)<input required type="number" min="0" step="1000" value={presetForm.minimumInvoiceAmount} onChange={e => setPresetForm(c => ({ ...c, minimumInvoiceAmount: e.target.value }))} /></label>
                  <label>Giảm (%)<input required type="number" min="0.01" max="100" step="0.01" value={presetForm.discountPercent} onChange={e => setPresetForm(c => ({ ...c, discountPercent: e.target.value }))} /></label>
                </> : <>
                  <label>Sản phẩm<select required disabled={!!presetForm.id} value={presetForm.productId} onChange={e => setPresetForm(c => ({ ...c, productId: e.target.value }))}><option value="">-- Chọn sản phẩm --</option>{library.products.map(p => <option key={p.id} value={p.id}>{p.name}</option>)}</select></label>
                  <label>Giảm (%)<input required type="number" min="0.01" max="100" step="0.01" value={presetForm.discountPercent} onChange={e => setPresetForm(c => ({ ...c, discountPercent: e.target.value }))} /></label>
                  <label>SL giới hạn (cái)<input type="number" min="1" step="1" placeholder="Không giới hạn" value={presetForm.quantityLimit} onChange={e => setPresetForm(c => ({ ...c, quantityLimit: e.target.value }))} /></label>
                </>}
              </div>
              <label className="admin-voucher-check">
                <input type="checkbox" checked={presetForm.active} onChange={e => setPresetForm(c => ({ ...c, active: e.target.checked }))} />
                Kích hoạt để dùng trong Chiến dịch khuyến mãi
              </label>
              <div className="admin-dialog-actions admin-voucher-actions">
                <button type="button" className="admin-dialog-cancel" disabled={presetBusy} onClick={() => setPresetForm(null)}><X size={16} /> Đóng</button>
                <button type="submit" className="admin-primary" disabled={presetBusy}>{presetBusy ? "Đang lưu..." : "Lưu"}</button>
              </div>
            </fieldset>
          </form>
        </div>
      </div>
    )}
    {promoType === "invoice" && (
      library.loading ? <p role="status">Đang tải khuyến mãi hóa đơn...</p> :
      library.error ? <div role="alert" className="admin-voucher-error">{library.error}</div> :
      !library.invoicePresets.length ? <p>Chưa có mức khuyến mãi hóa đơn nào. Bấm “Thêm mức hóa đơn” để tạo Mức 1, Mức 2, Mức 3...</p> : (
        <div className="admin-voucher-table">
          <table>
            <thead><tr><th>Mức</th><th>Hóa đơn tối thiểu</th><th>Giảm (%)</th><th>Trạng thái</th><th>Thao tác</th></tr></thead>
            <tbody>
              {library.invoicePresets.map(item => (
                <tr key={item.id}>
                  <td data-label="Mức"><span className="admin-voucher-badge is-active">{item.tierName}</span></td>
                  <td data-label="Hóa đơn tối thiểu"><strong>Đơn từ {money(item.minimumInvoiceAmount)}</strong></td>
                  <td data-label="Giảm (%)"><strong>{item.discountPercent}%</strong></td>
                  <td data-label="Trạng thái"><span className={"admin-voucher-badge " + (item.active ? "is-active" : "")}>{item.active ? "Đang bật" : "Đã tắt"}</span></td>
                  <td data-label="Thao tác"><div className="admin-voucher-actions">
                    <button className="admin-action" onClick={() => { setPresetError(""); setPresetForm({ kind: "invoice", id: item.id, tierName: item.tierName, minimumInvoiceAmount: String(item.minimumInvoiceAmount), discountPercent: String(item.discountPercent), active: item.active }); }}><Pencil size={15} /> Sửa</button>
                    <button className="admin-action" onClick={() => togglePreset("invoice", item)}><Power size={15} /> {item.active ? "Tắt" : "Bật"}</button>
                    <button className="admin-action" onClick={() => deletePreset("invoice", item)}><Trash2 size={15} /> Xóa</button>
                  </div></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )
    )}
    {promoType === "product" && (
      library.loading ? <p role="status">Đang tải khuyến mãi sản phẩm...</p> :
      library.error ? <div role="alert" className="admin-voucher-error">{library.error}</div> :
      !library.productPresets.length && !library.catalogSaleProducts.length && !library.currentCampaignProductOffers.length ? <p>Chưa có ưu đãi sản phẩm đang áp dụng. Bấm “Thêm KM sản phẩm” để tạo gói dùng trong chiến dịch.</p> : <>
        {library.catalogSaleProducts.length > 0 && <>
          <h3>Đang giảm giá trực tiếp trên danh mục</h3>
          <p>Mức giá ưu đãi được lưu trực tiếp trên sản phẩm.</p>
          <div className="admin-voucher-table">
            <table>
              <thead><tr><th>Sản phẩm</th><th>Giá gốc</th><th>Giá ưu đãi</th><th>Giảm (%)</th></tr></thead>
              <tbody>
                {visibleCatalogSaleProducts.map(item => (
                  <tr key={`catalog-sale-${item.productId}`}>
                    <td data-label="Sản phẩm"><strong>{item.productName}</strong></td>
                    <td data-label="Giá gốc"><del>{money(item.regularPrice)}</del></td>
                    <td data-label="Giá ưu đãi"><strong>{money(item.salePrice)}</strong></td>
                    <td data-label="Giảm (%)"><span className="admin-voucher-badge is-active">-{Math.round((1 - Number(item.salePrice) / Number(item.regularPrice)) * 100)}%</span></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <div className="admin-voucher-actions">
            <span>Trang {currentCatalogSalePage + 1} / {catalogSalePageCount} · {library.catalogSaleProducts.length} sản phẩm</span>
            <button className="admin-action" disabled={currentCatalogSalePage === 0} onClick={() => setCatalogSalePage(page => Math.max(0, page - 1))}>Trước</button>
            <button className="admin-action" disabled={currentCatalogSalePage + 1 >= catalogSalePageCount} onClick={() => setCatalogSalePage(page => Math.min(catalogSalePageCount - 1, page + 1))}>Sau</button>
          </div>
        </>}
        <h3>Đang ưu đãi theo chiến dịch</h3>
        {library.currentCampaignProductOffers.length === 0 ? <p>Hiện không có quy tắc sản phẩm trong chiến dịch đang hiệu lực.</p> : <>
          <p>Mức giảm được áp dụng khi thanh toán; quy tắc hết lượt không xuất hiện.</p>
          <div className="admin-voucher-table">
            <table>
              <thead><tr><th>Sản phẩm</th><th>Giảm (%)</th><th>Số lượng còn</th><th>Chiến dịch</th></tr></thead>
              <tbody>
                {library.currentCampaignProductOffers.map(item => (
                  <tr key={`campaign-product-${item.ruleId}`}>
                    <td data-label="Sản phẩm"><strong>{item.productName || `Sản phẩm #${item.productId}`}</strong></td>
                    <td data-label="Giảm (%)"><strong>{item.discountPercent}%</strong></td>
                    <td data-label="Số lượng còn">{item.quantityLimit != null ? <strong>{Math.max(0, item.quantityLimit - item.usedQuantity)} / {item.quantityLimit} cái</strong> : <span>Không giới hạn</span>}</td>
                    <td data-label="Chiến dịch"><strong>{item.campaignName}</strong><small>{item.campaignCode} · đến {campaignDate(item.campaignEndDate)}</small></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </>}
        {library.productPresets.length > 0 && <>
          <h3>Gói khuyến mãi dùng lại</h3>
          <div className="admin-voucher-table">
            <table>
              <thead><tr><th>Sản phẩm</th><th>Giảm (%)</th><th>Số lượng giới hạn</th><th>Trạng thái</th><th>Thao tác</th></tr></thead>
              <tbody>
                {library.productPresets.map(item => {
                  const productName = library.products.find(p => p.id === item.productId)?.name || `Sản phẩm #${item.productId}`;
                  return (
                    <tr key={item.id}>
                      <td data-label="Sản phẩm"><strong>{productName}</strong></td>
                      <td data-label="Giảm (%)"><strong>{item.discountPercent}%</strong></td>
                      <td data-label="SL giới hạn">{item.quantityLimit != null ? <><strong>{item.quantityLimit} cái</strong><small>Hết {item.quantityLimit} cái sẽ ngừng giảm</small></> : <span>Không giới hạn</span>}</td>
                      <td data-label="Trạng thái"><span className={"admin-voucher-badge " + (item.active ? "is-active" : "")}>{item.active ? "Đang bật" : "Đã tắt"}</span></td>
                      <td data-label="Thao tác"><div className="admin-voucher-actions">
                        <button className="admin-action" onClick={() => { setPresetError(""); setPresetForm({ kind: "product", id: item.id, productId: String(item.productId), discountPercent: String(item.discountPercent), quantityLimit: item.quantityLimit == null ? "" : String(item.quantityLimit), active: item.active }); }}><Pencil size={15} /> Sửa</button>
                        <button className="admin-action" onClick={() => togglePreset("product", item)}><Power size={15} /> {item.active ? "Tắt" : "Bật"}</button>
                        <button className="admin-action" onClick={() => deletePreset("product", item)}><Trash2 size={15} /> Xóa</button>
                      </div></td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </>}
      </>
    )}
    {promoType === "voucher" && <>
    <div className="admin-voucher-toolbar"><form onSubmit={e => { e.preventDefault(); setQuery(search.trim()); setPage(0); }}><input aria-label="Tìm mã giảm giá" value={search} maxLength={40} placeholder="Tìm theo mã..." onChange={e => setSearch(e.target.value)} /><button className="admin-action" aria-label="Tìm kiếm"><Search size={18} /></button></form>
      <label>Trạng thái<select value={state} onChange={e => { setState(e.target.value); setPage(0); }}><option value="">Tất cả</option>{Object.entries(labels).map(([value, label]) => <option value={value} key={value}>{label}</option>)}</select></label>
    </div>
    {error && <div role="alert" className="admin-voucher-error">{error} <button className="admin-action" onClick={() => setRevision(value => value + 1)}>Thử lại</button></div>}
    {loading ? <p role="status">Đang tải mã giảm giá...</p> : !error && (!data?.content?.length ? <p>Chưa có mã giảm giá phù hợp.</p> : <>
      <div className="admin-voucher-table"><table><thead><tr><th>Mã / Ưu đãi</th><th>Điều kiện</th><th>Thời gian</th><th>Lượt / Tiền giảm</th><th>Trạng thái</th><th>Thao tác</th></tr></thead><tbody>{data.content.map(v => <tr key={v.id}>
        <td data-label="Mã / Ưu đãi"><strong>{v.code}</strong><span>{v.discountType === "PERCENTAGE" ? v.discountValue + "%" : money(v.discountValue)}</span><small>{v.description}</small></td>
        <td data-label="Điều kiện"><span>Đơn từ {money(v.minOrderAmount)}</span>{v.maxDiscountAmount != null && <small>Giảm tối đa {money(v.maxDiscountAmount)}</small>}</td>
        <td data-label="Thời gian"><small>Từ: {v.startsAt ? displayDate(v.startsAt) : "Ngay khi bật"}</small><small>Đến: {displayDate(v.expiresAt)}</small></td>
        <td data-label="Lượt / Tiền giảm"><span>{v.usedCount} / {v.usageLimit ?? "∞"} lượt</span><small>Mỗi khách: {v.perCustomerLimit ?? "Không giới hạn"} lượt</small><small>{money(v.totalDiscount)} đã giảm*</small></td>
        <td data-label="Trạng thái"><span className={"admin-voucher-badge " + (v.state === "ACTIVE" ? "is-active" : "")}>{labels[v.state] || v.state}</span></td>
        <td data-label="Thao tác"><div className="admin-voucher-actions"><button className="admin-action" disabled={busy} onClick={() => start(v)}><Pencil size={15} /> Sửa</button><button className="admin-action" disabled={busy} onClick={() => toggle(v)}><Power size={15} /> {v.active ? "Tắt" : "Bật"}</button></div></td>
      </tr>)}</tbody></table></div><p className="admin-voucher-note">* Tổng tiền giảm trên đơn chưa hủy; lượt được hoàn khi hủy đơn có lịch sử sử dụng voucher mới.</p>
    </>)}
    <div className="admin-pagination"><button disabled={loading || page === 0} onClick={() => setPage(value => value - 1)}>Trước</button><span>Trang {page + 1} / {Math.max(1, data?.totalPages || 0)}</span><button disabled={loading || page + 1 >= (data?.totalPages || 0)} onClick={() => setPage(value => value + 1)}>Sau</button></div>
    </>}
  </section>;
}

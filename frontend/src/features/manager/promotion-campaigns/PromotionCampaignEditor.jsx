import React, { useEffect, useId, useRef } from 'react';
import { BadgePercent, Plus, Trash2, X } from 'lucide-react';
import {
  money,
  percentLabel,
  voucherDiscountLabel,
  voucherCapLabel,
} from './promotionCampaignUtils';

export function PromotionCampaignEditor({
  editor,
  setEditor,
  closeEditor,
  saving,
  optionsLoading,
  optionsError,
  saveCampaign,
  products,
  vouchers,
  invoicePresets,
  productPresets,
  productNames,
  formError,
  editing = false,
}) {
  const titleId = useId();
  const heading = useRef(null);
  useEffect(() => {
    heading.current?.focus();
  }, []);

  const addRule = (key, rule) =>
    setEditor((current) => ({ ...current, [key]: [...current[key], rule] }));
  const updateRule = (key, index, patch) =>
    setEditor((current) => ({
      ...current,
      [key]: current[key].map((rule, i) => (i === index ? { ...rule, ...patch } : rule)),
    }));
  const removeRule = (key, index) =>
    setEditor((current) => ({
      ...current,
      [key]: current[key].filter((_, i) => i !== index),
    }));

  const toggleProductPreset = (preset) => {
    const pid = String(preset.productId);
    setEditor((current) => {
      const exists = current.productRules.some((r) => r.productId === pid);
      return {
        ...current,
        productRules: exists
          ? current.productRules.filter((r) => r.productId !== pid)
          : [
              ...current.productRules,
              {
                productId: pid,
                discountPercent: String(preset.discountPercent),
                quantityLimit: preset.quantityLimit == null ? '' : String(preset.quantityLimit),
              },
            ],
      };
    });
  };

  const toggleInvoicePreset = (preset) => {
    const minAmt = String(preset.minimumInvoiceAmount);
    setEditor((current) => {
      const exists = current.invoiceRules.some(
        (r) => Number(r.minimumInvoiceAmount) === Number(minAmt),
      );
      return {
        ...current,
        invoiceRules: exists
          ? current.invoiceRules.filter((r) => Number(r.minimumInvoiceAmount) !== Number(minAmt))
          : [
              ...current.invoiceRules,
              {
                tierName: preset.tierName || '',
                minimumInvoiceAmount: minAmt,
                maxDiscountAmount: String(preset.maxDiscountAmount ?? ''),
                discountPercent: String(preset.discountPercent),
              },
            ],
      };
    });
  };

  const toggleVoucherPreset = (voucher) => {
    const vid = String(voucher.id);
    setEditor((current) => {
      const exists = current.voucherRules.some((r) => r.voucherId === vid);
      return {
        ...current,
        voucherRules: exists
          ? current.voucherRules.filter((r) => r.voucherId !== vid)
          : [...current.voucherRules, { voucherId: vid }],
      };
    });
  };

  const activeProductPresets = productPresets.filter((p) => p.active);
  const activeInvoicePresets = invoicePresets.filter((p) => p.active);
  const activeVouchers = vouchers.filter((v) => v.active);

  return (
    <aside
      className="promotion-editor-panel"
      aria-labelledby={titleId}
      onKeyDown={(event) => {
        if (event.key === 'Escape' && !saving) closeEditor();
      }}
    >
      <div className="promotion-detail-head">
        <h3 id={titleId} ref={heading} tabIndex={-1}>
          {editing ? 'Chỉnh sửa chiến dịch' : 'Tạo chiến dịch mới'}
        </h3>
        <button
          type="button"
          className="manager-icon-btn"
          aria-label="Đóng form chiến dịch"
          disabled={saving}
          onClick={closeEditor}
        >
          <X size={18} />
        </button>
      </div>
      <form onSubmit={saveCampaign} className="promotion-editor-form">
        <span className="promotion-kicker">
          <BadgePercent size={15} /> CẤU HÌNH ƯU ĐÃI
        </span>
        {optionsLoading && <p role="status">Đang tải ưu đãi có thể chọn...</p>}
        {optionsError && (
          <p className="promotion-error" role="alert">
            {optionsError}
          </p>
        )}
        <fieldset disabled={saving} className="promotion-editor-fields">
          <div className="promotion-campaign-fields">
            <label>
              Mã chiến dịch
              <input
                required
                disabled={editing}
                maxLength={40}
                value={editor.code}
                onChange={(event) =>
                  setEditor((current) => ({ ...current, code: event.target.value.toUpperCase() }))
                }
                placeholder="VD: TET2027"
              />
            </label>
            <label>
              Tên chiến dịch
              <input
                required
                maxLength={150}
                value={editor.name}
                onChange={(event) =>
                  setEditor((current) => ({ ...current, name: event.target.value }))
                }
                placeholder="Tên chương trình khuyến mãi"
              />
            </label>
            <label>
              Ngày bắt đầu
              <input
                required
                type="date"
                value={editor.startDate}
                onChange={(event) =>
                  setEditor((current) => ({ ...current, startDate: event.target.value }))
                }
              />
            </label>
            <label>
              Ngày kết thúc
              <input
                required
                type="date"
                min={editor.startDate || undefined}
                value={editor.endDate}
                onChange={(event) =>
                  setEditor((current) => ({ ...current, endDate: event.target.value }))
                }
              />
            </label>
          </div>

          <section className="promotion-rule-group">
            <div className="promotion-rule-heading">
              <div>
                <h4>Quy tắc theo sản phẩm</h4>
                <p>Chọn gói đã bật ở Khuyến mãi → Sản phẩm.</p>
              </div>
              {editing && (
                <button
                  type="button"
                  className="admin-action"
                  disabled={optionsLoading || products.length === 0}
                  onClick={() =>
                    addRule('productRules', {
                      productId: '',
                      discountPercent: '',
                      quantityLimit: '',
                    })
                  }
                >
                  <Plus size={15} /> Thêm sản phẩm
                </button>
              )}
            </div>
            {activeProductPresets.length > 0 && (
              <div className="promotion-preset-picks" aria-label="Chọn nhanh khuyến mãi sản phẩm">
                {activeProductPresets.map((preset) => {
                  const checked = editor.productRules.some(
                    (r) => r.productId === String(preset.productId),
                  );
                  const name =
                    productNames.get(String(preset.productId)) || `Sản phẩm #${preset.productId}`;
                  return (
                    <label
                      key={preset.id}
                      className={`promotion-preset-chip${checked ? ' is-checked' : ''}`}
                    >
                      <input
                        type="checkbox"
                        checked={checked}
                        onChange={() => toggleProductPreset(preset)}
                      />
                      <span>
                        {name} · <b>{percentLabel(preset.discountPercent)}</b>
                        {preset.quantityLimit != null ? ` (${preset.quantityLimit} cái)` : ''}
                      </span>
                    </label>
                  );
                })}
              </div>
            )}
            {!editing && !optionsLoading && activeProductPresets.length === 0 && (
              <p className="promotion-rule-empty">Chưa có gói sản phẩm để chọn.</p>
            )}
            {editing && (
              <>
                {editor.productRules.length === 0 && (
                  <p className="promotion-rule-empty">Chưa thêm quy tắc sản phẩm.</p>
                )}
                {editor.productRules.map((rule, index) => (
                  <div className="promotion-rule-row" key={`product-${index}`}>
                    <label>
                      Sản phẩm
                      <select
                        required
                        value={rule.productId}
                        onChange={(event) =>
                          updateRule('productRules', index, { productId: event.target.value })
                        }
                      >
                        <option value="">{optionsLoading ? 'Đang tải...' : 'Chọn sản phẩm'}</option>
                        {rule.productId && !productNames.has(rule.productId) && (
                          <option value={rule.productId}>Sản phẩm #{rule.productId}</option>
                        )}
                        {products.map((product) => (
                          <option
                            key={product.id}
                            value={product.id}
                            disabled={editor.productRules.some(
                              (other, otherIndex) =>
                                otherIndex !== index && other.productId === String(product.id),
                            )}
                          >
                            {product.name}
                          </option>
                        ))}
                      </select>
                    </label>
                    <label>
                      Giảm (%)
                      <input
                        required
                        type="number"
                        min="0.01"
                        max="100"
                        step="0.01"
                        value={rule.discountPercent}
                        onChange={(event) =>
                          updateRule('productRules', index, { discountPercent: event.target.value })
                        }
                      />
                    </label>
                    <label>
                      SL giới hạn (cái)
                      <input
                        type="number"
                        min="1"
                        step="1"
                        placeholder="Không giới hạn"
                        value={rule.quantityLimit ?? ''}
                        onChange={(event) =>
                          updateRule('productRules', index, { quantityLimit: event.target.value })
                        }
                      />
                    </label>
                    <button
                      type="button"
                      className="manager-icon-btn"
                      aria-label={`Xóa quy tắc sản phẩm ${index + 1}`}
                      onClick={() => removeRule('productRules', index)}
                    >
                      <Trash2 size={16} />
                    </button>
                  </div>
                ))}
              </>
            )}
          </section>

          <section className="promotion-rule-group">
            <div className="promotion-rule-heading">
              <div>
                <h4>Quy tắc theo hóa đơn (nhiều mức)</h4>
                <p>Chọn mức đã bật ở Khuyến mãi → Hóa đơn.</p>
              </div>
              {editing && (
                <button
                  type="button"
                  className="admin-action"
                  onClick={() =>
                    addRule('invoiceRules', {
                      tierName: `Mức ${editor.invoiceRules.length + 1}`,
                      minimumInvoiceAmount: '',
                      discountPercent: '',
                      maxDiscountAmount: '',
                    })
                  }
                >
                  <Plus size={15} /> Thêm mức
                </button>
              )}
            </div>
            {activeInvoicePresets.length > 0 && (
              <div className="promotion-preset-picks" aria-label="Chọn nhanh khuyến mãi hóa đơn">
                {activeInvoicePresets.map((preset) => {
                  const checked = editor.invoiceRules.some(
                    (r) => Number(r.minimumInvoiceAmount) === Number(preset.minimumInvoiceAmount),
                  );
                  return (
                    <label
                      key={preset.id}
                      className={`promotion-preset-chip${checked ? ' is-checked' : ''}`}
                    >
                      <input
                        type="checkbox"
                        checked={checked}
                        onChange={() => toggleInvoicePreset(preset)}
                      />
                      <span>
                        {preset.tierName}: từ {money(preset.minimumInvoiceAmount)} ·{' '}
                        <b>{percentLabel(preset.discountPercent)}</b>
                        {preset.maxDiscountAmount != null &&
                          ` · tối đa ${money(preset.maxDiscountAmount)}`}
                      </span>
                    </label>
                  );
                })}
              </div>
            )}
            {!editing && !optionsLoading && activeInvoicePresets.length === 0 && (
              <p className="promotion-rule-empty">Chưa có mức hóa đơn để chọn.</p>
            )}
            {editing && (
              <>
                {editor.invoiceRules.length === 0 && (
                  <p className="promotion-rule-empty">Chưa thêm quy tắc hóa đơn.</p>
                )}
                {editor.invoiceRules.map((rule, index) => (
                  <div className="promotion-rule-row" key={`invoice-${index}`}>
                    <label>
                      Mức
                      <input
                        maxLength={60}
                        placeholder={`Mức ${index + 1}`}
                        value={rule.tierName ?? ''}
                        onChange={(event) =>
                          updateRule('invoiceRules', index, { tierName: event.target.value })
                        }
                      />
                    </label>
                    <label>
                      Hóa đơn tối thiểu (đ)
                      <input
                        required
                        type="number"
                        min="0"
                        step="0.01"
                        value={rule.minimumInvoiceAmount}
                        onChange={(event) =>
                          updateRule('invoiceRules', index, {
                            minimumInvoiceAmount: event.target.value,
                          })
                        }
                      />
                    </label>
                    <label>
                      Giảm (%)
                      <input
                        required
                        type="number"
                        min="0.01"
                        max="100"
                        step="0.01"
                        value={rule.discountPercent}
                        onChange={(event) =>
                          updateRule('invoiceRules', index, { discountPercent: event.target.value })
                        }
                      />
                    </label>
                    <label>
                      Giảm tối đa (đ)
                      <input
                        type="number"
                        min="0.01"
                        step="0.01"
                        placeholder="Không giới hạn"
                        value={rule.maxDiscountAmount}
                        onChange={(event) =>
                          updateRule('invoiceRules', index, {
                            maxDiscountAmount: event.target.value,
                          })
                        }
                      />
                    </label>
                    <button
                      type="button"
                      className="manager-icon-btn"
                      aria-label={`Xóa quy tắc hóa đơn ${index + 1}`}
                      onClick={() => removeRule('invoiceRules', index)}
                    >
                      <Trash2 size={16} />
                    </button>
                  </div>
                ))}
              </>
            )}
          </section>

          <section className="promotion-rule-group">
            <div className="promotion-rule-heading">
              <div>
                <h4>Quy tắc theo voucher</h4>
                <p>Chọn mã ở Khuyến mãi → Voucher. Mức giảm và trần giảm lấy từ mã.</p>
              </div>
              {editing && (
                <button
                  type="button"
                  className="admin-action"
                  disabled={optionsLoading || vouchers.length === 0}
                  onClick={() => addRule('voucherRules', { voucherId: '' })}
                >
                  <Plus size={15} /> Thêm voucher
                </button>
              )}
            </div>
            {activeVouchers.length > 0 && (
              <div className="promotion-preset-picks" aria-label="Chọn nhanh voucher">
                {activeVouchers.map((voucher) => {
                  const checked = editor.voucherRules.some(
                    (r) => r.voucherId === String(voucher.id),
                  );
                  return (
                    <label
                      key={voucher.id}
                      className={`promotion-preset-chip${checked ? ' is-checked' : ''}`}
                    >
                      <input
                        type="checkbox"
                        checked={checked}
                        onChange={() => toggleVoucherPreset(voucher)}
                      />
                      <span>
                        {voucher.code} · <b>{voucherDiscountLabel(voucher)}</b> · Giảm tối đa{' '}
                        {voucherCapLabel(voucher)}
                      </span>
                    </label>
                  );
                })}
              </div>
            )}
            {!editing && !optionsLoading && activeVouchers.length === 0 && (
              <p className="promotion-rule-empty">Chưa có mã voucher để chọn.</p>
            )}
            {editing && (
              <>
                {editor.voucherRules.length === 0 && (
                  <p className="promotion-rule-empty">Chưa thêm quy tắc voucher.</p>
                )}
                {editor.voucherRules.map((rule, index) => {
                  const selectedVoucher =
                    vouchers.find((voucher) => String(voucher.id) === rule.voucherId) ??
                    (rule.discountType ? rule : null);
                  return (
                    <div className="promotion-rule-row" key={`voucher-${index}`}>
                      <label>
                        Voucher
                        <select
                          required
                          value={rule.voucherId}
                          onChange={(event) =>
                            updateRule('voucherRules', index, {
                              voucherId: event.target.value,
                              discountType: null,
                            })
                          }
                        >
                          <option value="">
                            {optionsLoading ? 'Đang tải...' : 'Chọn voucher'}
                          </option>
                          {rule.voucherId &&
                            !vouchers.some((voucher) => String(voucher.id) === rule.voucherId) && (
                              <option value={rule.voucherId}>Voucher #{rule.voucherId}</option>
                            )}
                          {vouchers.map((voucher) => (
                            <option
                              key={voucher.id}
                              value={voucher.id}
                              disabled={editor.voucherRules.some(
                                (other, otherIndex) =>
                                  otherIndex !== index && other.voucherId === String(voucher.id),
                              )}
                            >
                              {voucher.code}
                            </option>
                          ))}
                        </select>
                      </label>
                      <div>
                        <small>Mức giảm</small>
                        <p>{selectedVoucher ? voucherDiscountLabel(selectedVoucher) : '—'}</p>
                      </div>
                      <div>
                        <small>Giảm tối đa</small>
                        <p>{selectedVoucher ? voucherCapLabel(selectedVoucher) : '—'}</p>
                      </div>
                      <button
                        type="button"
                        className="manager-icon-btn"
                        aria-label={`Xóa quy tắc voucher ${index + 1}`}
                        onClick={() => removeRule('voucherRules', index)}
                      >
                        <Trash2 size={16} />
                      </button>
                    </div>
                  );
                })}
              </>
            )}
          </section>
        </fieldset>
        {formError && (
          <p className="promotion-error" role="alert">
            {formError}
          </p>
        )}
        <div className="admin-dialog-actions">
          <button type="button" className="admin-action" disabled={saving} onClick={closeEditor}>
            Hủy
          </button>
          <button type="submit" className="admin-primary" disabled={saving}>
            {saving ? 'Đang lưu...' : editing ? 'Lưu thay đổi' : 'Lưu chiến dịch'}
          </button>
        </div>
      </form>
    </aside>
  );
}

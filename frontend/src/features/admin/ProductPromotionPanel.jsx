import React from 'react';
import { Pencil, Power, Trash2 } from 'lucide-react';
import PromotionProductLists from './PromotionProductLists';

export default function ProductPromotionPanel({ library, onEdit, onToggle, onDelete }) {
  if (library.loading) return <p role="status">Đang tải khuyến mãi sản phẩm...</p>;
  if (library.error) {
    return (
      <div role="alert" className="admin-voucher-error">
        {library.error}
      </div>
    );
  }

  const productNames = new Map(library.products.map((product) => [product.id, product.name]));

  return (
    <>
      <PromotionProductLists
        products={library.products}
        offers={library.currentCampaignProductOffers}
      />
      {library.productPresets.length > 0 && (
        <details>
          <summary>Quản lý gói khuyến mãi dùng lại</summary>
          <div className="admin-voucher-table">
            <table>
              <thead>
                <tr>
                  <th>Sản phẩm</th>
                  <th>Giảm (%)</th>
                  <th>Số lượng giới hạn</th>
                  <th>Trạng thái</th>
                  <th>Thao tác</th>
                </tr>
              </thead>
              <tbody>
                {library.productPresets.map((preset) => (
                  <tr key={preset.id}>
                    <td data-label="Sản phẩm">
                      <strong>
                        {productNames.get(preset.productId) || `Sản phẩm #${preset.productId}`}
                      </strong>
                    </td>
                    <td data-label="Giảm (%)">
                      <strong>{preset.discountPercent}%</strong>
                    </td>
                    <td data-label="SL giới hạn">
                      {preset.quantityLimit == null ? (
                        <span>Không giới hạn</span>
                      ) : (
                        <>
                          <strong>{preset.quantityLimit} cái</strong>
                          <small>Hết {preset.quantityLimit} cái sẽ ngừng giảm</small>
                        </>
                      )}
                    </td>
                    <td data-label="Trạng thái">
                      <span className={'admin-voucher-badge ' + (preset.active ? 'is-active' : '')}>
                        {preset.active ? 'Đang bật' : 'Đã tắt'}
                      </span>
                    </td>
                    <td data-label="Thao tác">
                      <div className="admin-voucher-actions">
                        <button className="admin-action" onClick={() => onEdit(preset)}>
                          <Pencil size={15} /> Sửa
                        </button>
                        <button className="admin-action" onClick={() => onToggle(preset)}>
                          <Power size={15} /> {preset.active ? 'Tắt' : 'Bật'}
                        </button>
                        <button className="admin-action" onClick={() => onDelete(preset)}>
                          <Trash2 size={15} /> Xóa
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </details>
      )}
    </>
  );
}

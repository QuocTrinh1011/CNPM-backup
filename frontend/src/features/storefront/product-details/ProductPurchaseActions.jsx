import React from 'react';
import { QuantityControl } from '../QuantityControl';

export function ProductPurchaseActions({
  page,
  quickView,
  purchaseIntent,
  product,
  quantity,
  setQuantity,
  purchasing,
  purchase,
}) {
  const quantityControl = (
    <QuantityControl
      className="product-quantity-control"
      subject="sản phẩm"
      quantity={quantity}
      stock={product.stock}
      onUpdate={setQuantity}
      busy={purchasing}
      live
    />
  );
  const addButton = (
    <button
      type="button"
      className={
        quickView
          ? 'button quick-view-add-button'
          : page
            ? 'button product-add-button'
            : 'button button-dark add-modal'
      }
      disabled={!product.stock || purchasing}
      onClick={() => purchase()}
    >
      {product.stock ? (quickView ? 'THÊM VÀO GIỎ' : `THÊM ${quantity} VÀO GIỎ`) : 'TẠM HẾT HÀNG'}
    </button>
  );
  const buyButton = (
    <button
      type="button"
      className={
        quickView
          ? 'button quick-view-add-button buy-now-btn'
          : page
            ? 'buy-now-btn product-page-buy-button'
            : 'buy-now-btn'
      }
      disabled={!product.stock || purchasing}
      onClick={() => purchase(true)}
    >
      MUA NGAY
    </button>
  );
  return (
    <>
      {quickView ? (
        <div className="quick-view-purchase-row">
          {quantityControl}
          {purchaseIntent === 'buy' ? buyButton : addButton}
        </div>
      ) : page ? (
        <div className="product-page-purchase">
          <div className="product-page-purchase-row">
            {quantityControl}
            {addButton}
          </div>
          <small className="product-stock-count">Còn {product.stock} sản phẩm trong kho</small>
          {buyButton}
        </div>
      ) : (
        <>
          <div className="product-quantity">
            <label>
              SỐ LƯỢNG <b>{quantity}</b>
            </label>
            {quantityControl}
            <small>Còn {product.stock} sản phẩm trong kho</small>
          </div>
          <div className="product-modal-actions">
            {addButton}
            {buyButton}
          </div>
        </>
      )}
    </>
  );
}

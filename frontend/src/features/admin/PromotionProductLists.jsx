import React, { useState } from 'react';
import { dateLabel, money, percentLabel } from '../../shared/utils/promotion-utils';

const PAGE_SIZE = 20;
const normalize = (value) =>
  String(value ?? '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/\p{Diacritic}/gu, '')
    .replaceAll('đ', 'd');

function matches(query, fields) {
  const text = fields.map(normalize).join(' ');
  return normalize(query)
    .trim()
    .split(/\s+/)
    .every((word) => text.includes(word));
}

export default function PromotionProductLists({ products, offers }) {
  const [query, setQuery] = useState('');
  const [category, setCategory] = useState('');
  const [minPrice, setMinPrice] = useState('');
  const [maxPrice, setMaxPrice] = useState('');
  const [page, setPage] = useState(0);
  const productsById = new Map(products.map((product) => [product.id, product]));
  const categories = [
    ...new Set(offers.map((offer) => productsById.get(offer.productId)?.category).filter(Boolean)),
  ].sort((a, b) => a.localeCompare(b, 'vi'));
  const filtered = offers.filter((offer) => {
    const product = productsById.get(offer.productId);
    return (
      matches(query, [
        `#${offer.productId}`,
        offer.productName,
        offer.campaignCode,
        offer.campaignName,
        product?.category,
        product?.colors,
        product?.sizes,
      ]) &&
      (!category || product?.category === category) &&
      (minPrice === '' || offer.regularPrice >= Number(minPrice)) &&
      (maxPrice === '' || offer.regularPrice <= Number(maxPrice))
    );
  });
  const totalPages = Math.max(1, Math.ceil(filtered.length / PAGE_SIZE));
  const currentPage = Math.min(page, totalPages - 1);
  const visibleOffers = filtered.slice(currentPage * PAGE_SIZE, (currentPage + 1) * PAGE_SIZE);

  const changeFilter = (setter) => (event) => {
    setter(event.target.value);
    setPage(0);
  };

  return (
    <section className="admin-promotion-products">
      <h3>Sản phẩm đang ưu đãi theo chiến dịch</h3>
      <div className="admin-promotion-filters">
        <label>
          Tìm sản phẩm đang ưu đãi
          <input
            type="search"
            placeholder="Mã, tên, màu, size hoặc chiến dịch"
            value={query}
            onChange={changeFilter(setQuery)}
          />
        </label>
        <label>
          Danh sách
          <select value={category} onChange={changeFilter(setCategory)}>
            <option value="">Tất cả danh sách</option>
            {categories.map((name) => (
              <option key={name}>{name}</option>
            ))}
          </select>
        </label>
        <label>
          Giá gốc từ (đ)
          <input type="number" min="0" value={minPrice} onChange={changeFilter(setMinPrice)} />
        </label>
        <label>
          Giá gốc đến (đ)
          <input type="number" min="0" value={maxPrice} onChange={changeFilter(setMaxPrice)} />
        </label>
      </div>
      {visibleOffers.length === 0 ? (
        <p>
          {offers.length ? 'Không tìm thấy ưu đãi phù hợp.' : 'Hiện chưa có sản phẩm đang ưu đãi.'}
        </p>
      ) : (
        <>
          <div className="admin-voucher-table">
            <table>
              <thead>
                <tr>
                  <th>Sản phẩm</th>
                  <th>Giá gốc</th>
                  <th>Giá sau giảm</th>
                  <th>Giảm</th>
                  <th>Chiến dịch</th>
                </tr>
              </thead>
              <tbody>
                {visibleOffers.map((offer) => (
                  <tr key={offer.ruleId}>
                    <td data-label="Sản phẩm">
                      <strong>{offer.productName}</strong>
                      <small>#{offer.productId}</small>
                    </td>
                    <td data-label="Giá gốc">
                      <del>{money(offer.regularPrice)}</del>
                    </td>
                    <td data-label="Giá sau giảm">
                      <strong>{money(offer.salePrice)}</strong>
                    </td>
                    <td data-label="Giảm">
                      <strong>{percentLabel(offer.discountPercent)}</strong>
                    </td>
                    <td data-label="Chiến dịch">
                      <strong>{offer.campaignName}</strong>
                      <small>
                        {offer.campaignCode} · đến {dateLabel(offer.campaignEndDate)}
                      </small>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          {totalPages > 1 && (
            <div className="admin-voucher-toolbar admin-promotion-pages">
              <button
                type="button"
                className="admin-action"
                disabled={currentPage === 0}
                onClick={() => setPage(currentPage - 1)}
              >
                Trước
              </button>
              <span>
                Trang {currentPage + 1} / {totalPages} · {filtered.length} sản phẩm
              </span>
              <button
                type="button"
                className="admin-action"
                disabled={currentPage + 1 >= totalPages}
                onClick={() => setPage(currentPage + 1)}
              >
                Sau
              </button>
            </div>
          )}
        </>
      )}
    </section>
  );
}

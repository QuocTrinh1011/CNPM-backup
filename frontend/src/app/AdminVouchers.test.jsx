// @vitest-environment jsdom
import React from 'react';
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import AdminVouchers from '../features/admin/AdminVouchers';
import ManagerApp from './ManagerApp';
import { adminApi, adminRefreshSession } from '../api/manager-api';
vi.mock('../api/manager-api', async (original) => ({
  ...(await original()),
  adminApi: vi.fn(),
  adminRefreshSession: vi.fn(),
}));
const voucher = {
  id: 1,
  code: 'SHOP10',
  description: 'Khuyến mãi',
  discountType: 'PERCENTAGE',
  discountValue: 10,
  minOrderAmount: 0,
  usedCount: 1,
  usageLimit: 10,
  active: true,
  state: 'ACTIVE',
  totalDiscount: 10000,
};
beforeEach(() => {
  vi.resetAllMocks();
  adminApi.mockResolvedValue({ content: [voucher], totalPages: 2 });
  adminRefreshSession.mockResolvedValue({ manager: { fullName: 'Admin', role: 'MANAGER_SALES' } });
});
afterEach(cleanup);
it('defaults new vouchers to one use per customer but preserves old unlimited settings', async () => {
  render(<AdminVouchers />);
  await screen.findByText('SHOP10');
  fireEvent.click(screen.getByText('Tạo mã'));
  expect(screen.getByLabelText('Tối đa mỗi khách').value).toBe('1');
  fireEvent.click(screen.getByText('Đóng'));
  fireEvent.click(screen.getByText('Sửa'));
  expect(screen.getByLabelText('Tối đa mỗi khách').value).toBe('');
  fireEvent.change(screen.getByLabelText('Tối đa mỗi khách'), { target: { value: '1' } });
  expect(screen.getByText(/Giảm giới hạn chỉ áp dụng/)).toBeTruthy();
});
it('renders via direct admin route, filters, searches and paginates', async () => {
  window.history.replaceState({}, '', '/manager/vouchers');
  render(<ManagerApp />);
  await screen.findByText('SHOP10');
  fireEvent.change(screen.getByLabelText('Tìm mã giảm giá'), { target: { value: 'SHOP' } });
  fireEvent.click(screen.getByLabelText('Tìm kiếm'));
  await waitFor(() => expect(adminApi.mock.calls.at(-1)[0]).toContain('search=SHOP'));
  fireEvent.change(screen.getByLabelText('Trạng thái'), { target: { value: 'ACTIVE' } });
  await waitFor(() => expect(adminApi.mock.calls.at(-1)[0]).toContain('state=ACTIVE'));
  await waitFor(() => expect(screen.getByText('Sau').disabled).toBe(false));
  fireEvent.click(screen.getByText('Sau'));
  await waitFor(() => expect(adminApi.mock.calls.at(-1)[0]).toContain('page=1'));
});
it('creates a normalized fixed voucher and preserves form after API failure', async () => {
  render(<AdminVouchers />);
  await screen.findByText('SHOP10');
  fireEvent.click(screen.getByText('Tạo mã'));
  fireEvent.change(screen.getByLabelText('Mã giảm giá'), { target: { value: 'sale30' } });
  fireEvent.change(screen.getByLabelText('Loại giảm'), { target: { value: 'FIXED_AMOUNT' } });
  fireEvent.change(screen.getByLabelText('Giá trị giảm'), { target: { value: '30000' } });
  adminApi.mockRejectedValueOnce(new Error('Mã đã tồn tại'));
  fireEvent.click(screen.getByText('Lưu mã'));
  await screen.findByText('Mã đã tồn tại');
  expect(screen.getByLabelText('Mã giảm giá').value).toBe('SALE30');
  expect(adminApi).toHaveBeenCalledWith(
    '/api/manager/vouchers',
    expect.objectContaining({
      method: 'POST',
      body: expect.objectContaining({
        code: 'SALE30',
        discountType: 'FIXED_AMOUNT',
        discountValue: 30000,
        usageLimit: null,
      }),
    }),
  );
  fireEvent.click(screen.getByText('Lưu mã'));
  await screen.findByText('Đã lưu mã giảm giá.');
});
it('keeps code immutable on edit and disables repeated mutations', async () => {
  render(<AdminVouchers />);
  await screen.findByText('SHOP10');
  const edit = screen.getByRole('button', { name: 'Sửa' });
  fireEvent.click(edit);
  expect(screen.getByRole('complementary', { name: 'Chỉnh sửa mã SHOP10' })).toBeTruthy();
  expect(screen.queryByRole('dialog')).toBeNull();
  expect(screen.getByRole('table')).toBeTruthy();
  expect(screen.getByLabelText('Mã giảm giá').disabled).toBe(true);
  fireEvent.click(screen.getByText('Đóng'));
  expect(screen.queryByRole('complementary', { name: 'Chỉnh sửa mã SHOP10' })).toBeNull();
  expect(document.activeElement).toBe(edit);
  let finish;
  adminApi.mockImplementationOnce(() => new Promise((resolve) => (finish = resolve)));
  fireEvent.click(screen.getByText('Tắt'));
  fireEvent.click(screen.getByText('Tắt'));
  expect(adminApi.mock.calls.filter(([, args]) => args?.method === 'PATCH')).toHaveLength(1);
  finish({});
  await screen.findByText('Đã tắt mã giảm giá.');
});
it('recovers list errors with retry', async () => {
  adminApi.mockRejectedValueOnce(new Error('Không kết nối được'));
  render(<AdminVouchers />);
  await screen.findByText('Không kết nối được');
  fireEvent.click(screen.getByText('Thử lại'));
  await screen.findByText('SHOP10');
});
it('shows and filters only active campaign products with both prices', async () => {
  adminApi.mockImplementation(async (url) => {
    if (url === '/api/manager/promotion-library')
      return {
        currentCampaignProductOffers: [
          {
            ruleId: 10,
            productId: 7,
            productName: 'Áo mẫu',
            regularPrice: 399000,
            salePrice: 359100,
            discountPercent: 10,
            campaignName: 'Ưu đãi cuối năm',
            campaignCode: 'TET',
            campaignEndDate: '2026-12-31',
          },
          {
            ruleId: 11,
            productId: 8,
            productName: 'Quần kaki',
            regularPrice: 499000,
            salePrice: 439120,
            discountPercent: 12,
            campaignName: 'Mùa lễ',
            campaignCode: 'KAKI',
            campaignEndDate: '2026-12-31',
          },
        ],
      };
    if (url.includes('/products?'))
      return {
        totalPages: 1,
        content: [
          { id: 7, name: 'Áo mẫu', price: 399000, colors: 'Đen', sizes: 'L', category: 'Áo' },
          { id: 8, name: 'Quần kaki', price: 499000, colors: 'Xanh', category: 'Quần' },
          { id: 9, name: 'Áo không ưu đãi', price: 299000, colors: 'Đen', category: 'Áo' },
        ],
      };
    return { content: [], totalPages: 1 };
  });
  render(<AdminVouchers />);
  fireEvent.click(screen.getByRole('tab', { name: 'Sản phẩm' }));
  await screen.findByText('TET · đến 31/12/2026');
  expect(screen.queryByText('Áo không ưu đãi')).toBeNull();
  expect(screen.queryByRole('heading', { name: 'Danh sách sản phẩm' })).toBeNull();
  expect(screen.getByRole('columnheader', { name: 'Giá gốc' })).toBeTruthy();
  expect(screen.getByRole('columnheader', { name: 'Giá sau giảm' })).toBeTruthy();
  expect(screen.getByText(/399\.000/)).toBeTruthy();
  expect(screen.getByText(/359\.100/)).toBeTruthy();
  const search = screen.getByLabelText('Tìm sản phẩm đang ưu đãi');
  fireEvent.change(search, { target: { value: 'ao den tet' } });
  expect(screen.queryByText('Quần kaki')).toBeNull();
  expect(screen.getByText('Áo mẫu')).toBeTruthy();
  fireEvent.change(search, { target: { value: '' } });
  fireEvent.change(screen.getByLabelText('Giá gốc đến (đ)'), { target: { value: '450000' } });
  expect(screen.getByText('Áo mẫu')).toBeTruthy();
  expect(screen.queryByText('Quần kaki')).toBeNull();
  expect(screen.queryByText('Số lượng ưu đãi còn')).toBeNull();
});

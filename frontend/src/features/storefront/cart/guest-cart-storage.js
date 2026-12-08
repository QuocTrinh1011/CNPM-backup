export const GUEST_CART_KEY = 'nova-guest-cart';
const legacyGuestCartKey = 'anh-lon-shop-guest-cart';

export const emptyCart = () => ({ items: [], subtotal: 0, itemCount: 0 });

export const readGuestCart = () => {
  if (typeof window === 'undefined') return emptyCart();
  try {
    const stored =
      window.localStorage.getItem(GUEST_CART_KEY) ?? window.localStorage.getItem(legacyGuestCartKey);
    const value = JSON.parse(stored);
    return value?.items ? value : emptyCart();
  } catch {
    return emptyCart();
  }
};

export const saveGuestCart = (value) => {
  if (typeof window === 'undefined') return;
  window.localStorage.setItem(GUEST_CART_KEY, JSON.stringify(value));
  window.localStorage.removeItem(legacyGuestCartKey);
};

export const clearGuestCart = () => {
  if (typeof window === 'undefined') return;
  window.localStorage.removeItem(legacyGuestCartKey);
  window.localStorage.removeItem(GUEST_CART_KEY);
};

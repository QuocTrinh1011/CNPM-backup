-- Sau migration 032. Chỉ nạp hạn mức mẫu cho database local htttdn.
DO $$
BEGIN
    IF current_database() <> 'htttdn'
       OR NOT coalesce(inet_server_addr() IN ('127.0.0.1'::inet, '::1'::inet), FALSE) THEN
        RAISE EXCEPTION 'Catalog sale sample quantities require local database htttdn.';
    END IF;
END $$;

UPDATE products
SET catalog_sale_limit = 5 + mod(product_id, 6)
WHERE active
  AND sale_price > 0
  AND sale_price < price
  AND catalog_sale_limit IS NULL;

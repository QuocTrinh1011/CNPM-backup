ALTER TABLE products
    ADD COLUMN IF NOT EXISTS catalog_sale_limit INTEGER CHECK (catalog_sale_limit > 0),
    ADD COLUMN IF NOT EXISTS catalog_sale_used INTEGER NOT NULL DEFAULT 0 CHECK (catalog_sale_used >= 0);

ALTER TABLE order_items
    ADD COLUMN IF NOT EXISTS catalog_sale_reserved BOOLEAN NOT NULL DEFAULT FALSE;

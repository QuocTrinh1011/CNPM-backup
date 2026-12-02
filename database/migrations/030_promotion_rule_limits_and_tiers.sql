ALTER TABLE promotion_product_rules
    ADD COLUMN IF NOT EXISTS quantity_limit INTEGER CHECK (quantity_limit IS NULL OR quantity_limit > 0);
ALTER TABLE promotion_product_rules
    ADD COLUMN IF NOT EXISTS used_quantity INTEGER NOT NULL DEFAULT 0 CHECK (used_quantity >= 0);

ALTER TABLE promotion_invoice_rules
    ADD COLUMN IF NOT EXISTS tier_name VARCHAR(60);

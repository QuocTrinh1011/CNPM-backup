ALTER TABLE promotion_invoice_presets
    ADD COLUMN IF NOT EXISTS max_discount_amount NUMERIC(15,2) CHECK (max_discount_amount > 0);

ALTER TABLE promotion_invoice_rules
    ADD COLUMN IF NOT EXISTS max_discount_amount NUMERIC(15,2) CHECK (max_discount_amount > 0);

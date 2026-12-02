CREATE TABLE IF NOT EXISTS promotion_invoice_presets (
    id BIGSERIAL PRIMARY KEY,
    tier_name VARCHAR(60) NOT NULL,
    minimum_invoice_amount NUMERIC(15,2) NOT NULL CHECK (minimum_invoice_amount >= 0),
    discount_percent NUMERIC(5,2) NOT NULL CHECK (discount_percent > 0 AND discount_percent <= 100),
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS promotion_product_presets (
    id BIGSERIAL PRIMARY KEY,
    product_id BIGINT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    discount_percent NUMERIC(5,2) NOT NULL CHECK (discount_percent > 0 AND discount_percent <= 100),
    quantity_limit INTEGER CHECK (quantity_limit IS NULL OR quantity_limit > 0),
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_promotion_product_preset UNIQUE(product_id)
);

ALTER TABLE order_promotion_details
    ADD COLUMN IF NOT EXISTS product_rule_id BIGINT REFERENCES promotion_product_rules(id) ON DELETE SET NULL;
ALTER TABLE order_promotion_details
    ADD COLUMN IF NOT EXISTS applied_quantity INTEGER NOT NULL DEFAULT 0;
ALTER TABLE order_promotion_details
    ADD COLUMN IF NOT EXISTS released_at TIMESTAMPTZ;

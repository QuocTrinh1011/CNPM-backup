CREATE TABLE IF NOT EXISTS order_promotion_details (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    campaign_id BIGINT REFERENCES promotion_campaigns(id) ON DELETE SET NULL,
    campaign_code VARCHAR(40),
    campaign_name VARCHAR(150),
    rule_type VARCHAR(20) NOT NULL,
    target_label VARCHAR(255) NOT NULL,
    discount_percent NUMERIC(5,2),
    discount_amount NUMERIC(15,2) NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_order_promotion_details_order ON order_promotion_details(order_id, id);

BEGIN;

WITH campaign_seed(code, name, discount, product_ids) AS (
    VALUES
        ('DEMO-T12-AOTHUN', 'Áo thun tháng 12', 10, ARRAY[5, 7, 12]),
        ('DEMO-T12-AOPOLO', 'Polo cuối năm', 12, ARRAY[14, 15, 18]),
        ('DEMO-T12-AOKHOAC', 'Áo khoác mùa lễ', 15, ARRAY[2, 9, 10]),
        ('DEMO-T12-QUAN', 'Quần nam cuối năm', 8, ARRAY[3, 16, 17]),
        ('DEMO-T12-SETDO', 'Set đồ tháng 12', 14, ARRAY[30, 160, 198]),
        ('DEMO-T12-CUOITUAN', 'Ưu đãi cuối tuần tháng 12', 11, ARRAY[11, 13, 25])
),
valid_campaigns AS (
    SELECT seed.*
    FROM campaign_seed seed
    WHERE (
        SELECT count(*) FROM products p
        WHERE p.product_id = ANY(seed.product_ids) AND p.active AND p.quantity_remaining > 0
    ) = cardinality(seed.product_ids)
),
new_campaigns AS (
    INSERT INTO promotion_campaigns (campaign_code, name, start_date, end_date)
    SELECT code, name, DATE '2026-12-03', DATE '2026-12-31' FROM valid_campaigns
    ON CONFLICT (campaign_code) DO NOTHING
    RETURNING id, campaign_code
)
INSERT INTO promotion_product_rules (campaign_id, product_id, discount_percent)
SELECT campaign.id, product.id, seed.discount
FROM new_campaigns campaign
JOIN valid_campaigns seed ON seed.code = campaign.campaign_code
CROSS JOIN LATERAL unnest(seed.product_ids) AS product(id);

COMMIT;

BEGIN;

UPDATE survey_definitions
SET description = replace(description, 'ANH LỚN SHOP', 'NOVA')
WHERE description LIKE '%ANH LỚN SHOP%';

WITH renamed_voucher AS (
    UPDATE store_vouchers
    SET code = 'NOVA10'
    WHERE upper(code) = 'ANHLON10'
      AND NOT EXISTS (SELECT 1 FROM store_vouchers WHERE upper(code) = 'NOVA10')
    RETURNING id
), renamed_orders AS (
    UPDATE orders
    SET voucher_code = 'NOVA10'
    WHERE upper(voucher_code) = 'ANHLON10'
      AND EXISTS (SELECT 1 FROM renamed_voucher)
    RETURNING order_id
)
UPDATE order_promotion_details
SET target_label = 'NOVA10'
WHERE rule_type = 'VOUCHER'
  AND upper(target_label) = 'ANHLON10'
  AND order_id IN (SELECT order_id FROM renamed_orders);

COMMIT;

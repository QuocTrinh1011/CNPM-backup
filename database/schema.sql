-- Schema cho database PostgreSQL htttdn.
-- Phần đầu giữ mô hình categories/products/customers/orders hiện dùng
-- của dự án; các cột/bảng mở rộng phục vụ luồng customer storefront.

CREATE TABLE IF NOT EXISTS categories (
    category_id BIGSERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_categories_name ON categories(name);

CREATE TABLE IF NOT EXISTS products (
    product_id BIGSERIAL PRIMARY KEY,
    category_id BIGINT NOT NULL REFERENCES categories(category_id),
    name VARCHAR(150) NOT NULL,
    color VARCHAR(1000),
    size VARCHAR(1000),
    price NUMERIC(12,2) NOT NULL CHECK (price >= 0),
    quantity_remaining INTEGER NOT NULL DEFAULT 0 CHECK (quantity_remaining >= 0)
);

ALTER TABLE products ADD COLUMN IF NOT EXISTS gender VARCHAR(20) NOT NULL DEFAULT 'NAM';
ALTER TABLE products ADD COLUMN IF NOT EXISTS description VARCHAR(4000);
ALTER TABLE products ADD COLUMN IF NOT EXISTS material VARCHAR(255);
ALTER TABLE products ADD COLUMN IF NOT EXISTS sale_price NUMERIC(12,2);
ALTER TABLE products ADD COLUMN IF NOT EXISTS catalog_sale_limit INTEGER CHECK (catalog_sale_limit > 0);
ALTER TABLE products ADD COLUMN IF NOT EXISTS catalog_sale_used INTEGER NOT NULL DEFAULT 0 CHECK (catalog_sale_used >= 0);
ALTER TABLE products ADD COLUMN IF NOT EXISTS image_url VARCHAR(2000);
ALTER TABLE products ADD COLUMN IF NOT EXISTS color_images JSONB NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE products ADD COLUMN IF NOT EXISTS badge VARCHAR(80);
ALTER TABLE products ADD COLUMN IF NOT EXISTS featured BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE products ADD COLUMN IF NOT EXISTS active BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE products ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT now();
ALTER TABLE products ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

CREATE TABLE IF NOT EXISTS customers (
    customer_id BIGSERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    age SMALLINT,
    preferences VARCHAR(4000),
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE customers ADD COLUMN IF NOT EXISTS email VARCHAR(255);
ALTER TABLE customers ADD COLUMN IF NOT EXISTS phone VARCHAR(40);
ALTER TABLE customers ADD COLUMN IF NOT EXISTS role VARCHAR(20) NOT NULL DEFAULT 'CUSTOMER';
ALTER TABLE customers ADD COLUMN IF NOT EXISTS locked BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE customers ADD COLUMN IF NOT EXISTS lock_reason VARCHAR(2000);
ALTER TABLE customers ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE UNIQUE INDEX IF NOT EXISTS uq_customers_email ON customers(email) WHERE email IS NOT NULL;

CREATE TABLE IF NOT EXISTS orders (
    order_id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id),
    total_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    shipping_fee NUMERIC(15,2) NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING'
);

ALTER TABLE orders ADD COLUMN IF NOT EXISTS order_code BIGINT;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS payment_status VARCHAR(30) DEFAULT 'PENDING';
ALTER TABLE orders ADD COLUMN IF NOT EXISTS payment_method VARCHAR(30);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS delivery_address VARCHAR(1000);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();
ALTER TABLE orders ADD COLUMN IF NOT EXISTS stock_released BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS shipping_fee NUMERIC(15,2) NOT NULL DEFAULT 0;
-- Có thể orders đã có dữ liệu từ phiên bản cũ. Tách bước backfill để PostgreSQL
-- không cố thêm cột NOT NULL vào các dòng cũ đang có giá trị NULL.
ALTER TABLE orders ADD COLUMN IF NOT EXISTS discount_amount NUMERIC(15,2);
UPDATE orders SET discount_amount = 0 WHERE discount_amount IS NULL;
ALTER TABLE orders ALTER COLUMN discount_amount SET DEFAULT 0;
ALTER TABLE orders ALTER COLUMN discount_amount SET NOT NULL;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS voucher_code VARCHAR(40);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS tracking_code VARCHAR(120);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS cancel_reason VARCHAR(1000);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS return_reason VARCHAR(1000);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS return_status VARCHAR(30) NOT NULL DEFAULT 'NONE';
ALTER TABLE orders ADD COLUMN IF NOT EXISTS return_requested_at TIMESTAMPTZ;

CREATE UNIQUE INDEX IF NOT EXISTS uq_orders_order_code ON orders(order_code) WHERE order_code IS NOT NULL;
CREATE TABLE IF NOT EXISTS order_return_events (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL REFERENCES orders(order_id),
    manager_id BIGINT REFERENCES customers(customer_id),
    manager_name VARCHAR(255) NOT NULL,
    status VARCHAR(30) NOT NULL,
    note VARCHAR(1000) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_return_event_order_status UNIQUE(order_id,status),
    CONSTRAINT chk_return_event_status CHECK(status IN ('APPROVED','REJECTED','COMPLETED'))
);
CREATE INDEX IF NOT EXISTS idx_return_events_order ON order_return_events(order_id,id);

CREATE TABLE IF NOT EXISTS order_items (
    order_item_id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id BIGINT NOT NULL REFERENCES products(product_id),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    unit_price NUMERIC(12,2) NOT NULL
);

ALTER TABLE order_items ADD COLUMN IF NOT EXISTS size VARCHAR(1000);
ALTER TABLE order_items ADD COLUMN IF NOT EXISTS color VARCHAR(1000);
ALTER TABLE order_items ADD COLUMN IF NOT EXISTS catalog_sale_reserved BOOLEAN NOT NULL DEFAULT FALSE;

CREATE TABLE IF NOT EXISTS cart_items (
    id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    product_id BIGINT NOT NULL REFERENCES products(product_id),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    size VARCHAR(1000),
    color VARCHAR(1000)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_cart_customer_product_variant
    ON cart_items(customer_id, product_id, COALESCE(size, ''), COALESCE(color, ''));

CREATE TABLE IF NOT EXISTS wishlists (
    id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    product_id BIGINT NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(customer_id, product_id)
);

CREATE TABLE IF NOT EXISTS customer_addresses (
    id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    label VARCHAR(80),
    recipient_name VARCHAR(150) NOT NULL,
    phone VARCHAR(40) NOT NULL,
    address_line VARCHAR(500) NOT NULL,
    ward VARCHAR(100),
    district VARCHAR(100),
    province VARCHAR(100),
    default_address BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS store_vouchers (
    id BIGSERIAL PRIMARY KEY,
    code VARCHAR(40) NOT NULL UNIQUE,
    discount_type VARCHAR(20) NOT NULL DEFAULT 'PERCENTAGE',
    discount_value NUMERIC(12,2) NOT NULL CHECK (discount_value > 0),
    min_order_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    usage_limit INTEGER,
    used_count INTEGER NOT NULL DEFAULT 0,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    starts_at TIMESTAMPTZ,
    expires_at TIMESTAMPTZ
);

ALTER TABLE store_vouchers ADD COLUMN IF NOT EXISTS description VARCHAR(1000);
ALTER TABLE store_vouchers ADD COLUMN IF NOT EXISTS max_discount_amount NUMERIC(12,2);
CREATE UNIQUE INDEX IF NOT EXISTS ux_store_vouchers_code_ci ON store_vouchers (upper(code));
CREATE TABLE IF NOT EXISTS voucher_usages (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL UNIQUE REFERENCES orders(order_id),
    voucher_id BIGINT NOT NULL REFERENCES store_vouchers(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    released_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS customer_notifications (
    id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    title VARCHAR(150) NOT NULL,
    content VARCHAR(2000) NOT NULL,
    type VARCHAR(30),
    order_id BIGINT REFERENCES orders(order_id) ON DELETE SET NULL,
    read_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS password_reset_tokens (
    id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    token_hash VARCHAR(128) NOT NULL UNIQUE,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS feedback (
    feedback_id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id),
    content TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE feedback ADD COLUMN IF NOT EXISTS product_id BIGINT REFERENCES products(product_id);
ALTER TABLE feedback ADD COLUMN IF NOT EXISTS rating INTEGER NOT NULL DEFAULT 5 CHECK (rating BETWEEN 1 AND 5);
ALTER TABLE feedback ADD COLUMN IF NOT EXISTS status VARCHAR(30) NOT NULL DEFAULT 'NEW';
ALTER TABLE feedback ADD COLUMN IF NOT EXISTS admin_response VARCHAR(4000);
ALTER TABLE feedback ADD COLUMN IF NOT EXISTS processed_at TIMESTAMPTZ;
ALTER TABLE feedback ADD COLUMN IF NOT EXISTS hidden BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE feedback ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

ALTER TABLE feedback ADD COLUMN IF NOT EXISTS order_id BIGINT REFERENCES orders(order_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_feedback_order_product ON feedback(order_id, product_id);

-- survey_definitions là mẫu khảo sát mà frontend hiển thị cho khách hàng.
CREATE TABLE IF NOT EXISTS survey_definitions (
    id BIGSERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description VARCHAR(4000),
    status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
    starts_at TIMESTAMPTZ,
    ends_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS survey_questions (
    id BIGSERIAL PRIMARY KEY,
    survey_id BIGINT NOT NULL REFERENCES survey_definitions(id) ON DELETE CASCADE,
    text VARCHAR(1000) NOT NULL,
    type VARCHAR(30) NOT NULL DEFAULT 'TEXT',
    display_order INTEGER NOT NULL DEFAULT 0,
    options_json VARCHAR(4000),
    required BOOLEAN NOT NULL DEFAULT TRUE
);

ALTER TABLE survey_definitions ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE TABLE IF NOT EXISTS survey_responses (
    id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id),
    survey_id BIGINT NOT NULL REFERENCES survey_definitions(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(customer_id, survey_id)
);

CREATE TABLE IF NOT EXISTS survey_answers (
    id BIGSERIAL PRIMARY KEY,
    response_id BIGINT NOT NULL REFERENCES survey_responses(id) ON DELETE CASCADE,
    question_id BIGINT NOT NULL REFERENCES survey_questions(id),
    answer VARCHAR(4000) NOT NULL
);

-- Database cũ có thể còn các khóa ngoại survey_id trỏ nhầm sang bảng surveys.
-- Backend hiện dùng survey_definitions nên chỉ giữ khóa ngoại đúng này.
DO $$
DECLARE constraint_row RECORD;
BEGIN
    FOR constraint_row IN
        SELECT conname
        FROM pg_constraint
        WHERE conrelid = 'survey_questions'::regclass
          AND contype = 'f'
          AND to_regclass('public.surveys') IS NOT NULL
          AND confrelid = to_regclass('public.surveys')
    LOOP
        EXECUTE format('ALTER TABLE survey_questions DROP CONSTRAINT %I', constraint_row.conname);
    END LOOP;

    FOR constraint_row IN
        SELECT conname
        FROM pg_constraint
        WHERE conrelid = 'survey_responses'::regclass
          AND contype = 'f'
          AND to_regclass('public.surveys') IS NOT NULL
          AND confrelid = to_regclass('public.surveys')
    LOOP
        EXECUTE format('ALTER TABLE survey_responses DROP CONSTRAINT %I', constraint_row.conname);
    END LOOP;

    FOR constraint_row IN
        SELECT conname
        FROM pg_constraint
        WHERE conrelid = 'survey_responses'::regclass
          AND contype = 'f'
          AND to_regclass('public.users') IS NOT NULL
          AND confrelid = to_regclass('public.users')
    LOOP
        EXECUTE format('ALTER TABLE survey_responses DROP CONSTRAINT %I', constraint_row.conname);
    END LOOP;
END $$;

-- Bổ sung sequence cho database cũ nếu cột id của survey_questions chưa có default.
CREATE SEQUENCE IF NOT EXISTS survey_questions_id_seq;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'survey_questions'
          AND column_name = 'id'
          AND column_default IS NULL
          AND is_identity = 'NO'
    ) THEN
        ALTER TABLE survey_questions ALTER COLUMN id SET DEFAULT nextval('survey_questions_id_seq');
        PERFORM setval('survey_questions_id_seq', COALESCE((SELECT MAX(id) FROM survey_questions), 0) + 1, false);
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS refresh_tokens (
    id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    token_hash VARCHAR(128) NOT NULL UNIQUE,
    family_id VARCHAR(64) NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    audience VARCHAR(20) NOT NULL DEFAULT 'CUSTOMER',
    revoke_reason VARCHAR(80),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    revoked_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS payments (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL UNIQUE REFERENCES orders(order_id),
    amount NUMERIC(15,2) NOT NULL,
    payment_link_id VARCHAR(255),
    checkout_url VARCHAR(2000),
    qr_code TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE payments ADD COLUMN IF NOT EXISTS qr_code TEXT;

CREATE TABLE IF NOT EXISTS payment_attempts (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL REFERENCES orders(order_id),
    provider_order_code BIGINT NOT NULL UNIQUE,
    payment_link_id VARCHAR(255),
    checkout_url VARCHAR(2000),
    qr_code TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_payment_attempts_order ON payment_attempts(order_id, id DESC);

CREATE TABLE IF NOT EXISTS payment_webhook_events (
    id BIGSERIAL PRIMARY KEY,
    event_key VARCHAR(255) NOT NULL UNIQUE,
    order_code BIGINT,
    received_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id);
CREATE INDEX IF NOT EXISTS idx_products_catalog ON products(active, gender, category_id);
CREATE INDEX IF NOT EXISTS idx_orders_customer ON orders(customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_customer_created ON orders(customer_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_order_items_order ON order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product ON order_items(product_id);
CREATE INDEX IF NOT EXISTS idx_feedback_customer ON feedback(customer_id);
CREATE INDEX IF NOT EXISTS idx_refresh_tokens_hash ON refresh_tokens(token_hash);
CREATE INDEX IF NOT EXISTS idx_wishlists_customer ON wishlists(customer_id);
CREATE INDEX IF NOT EXISTS idx_addresses_customer ON customer_addresses(customer_id);
CREATE INDEX IF NOT EXISTS idx_notifications_customer_created ON customer_notifications(customer_id, created_at DESC);
-- Run before starting the updated backend. No historical feedback is reassigned.
BEGIN;
ALTER TABLE feedback ADD COLUMN IF NOT EXISTS order_id BIGINT REFERENCES orders(order_id);
DO $$
DECLARE old_constraint RECORD;
BEGIN
 FOR old_constraint IN
  SELECT c.conname FROM pg_constraint c
  WHERE c.conrelid='feedback'::regclass AND c.contype='u'
  AND (SELECT array_agg(a.attname::text ORDER BY a.attname)
       FROM unnest(c.conkey) k JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=k)
      = ARRAY['customer_id','product_id']::text[]
 LOOP
  EXECUTE format('ALTER TABLE feedback DROP CONSTRAINT %I',old_constraint.conname);
 END LOOP;
END $$;
DROP INDEX IF EXISTS uq_feedback_customer_product;
CREATE UNIQUE INDEX IF NOT EXISTS uq_feedback_order_product ON feedback(order_id,product_id);
ALTER TABLE store_vouchers ADD COLUMN IF NOT EXISTS owner_customer_id BIGINT REFERENCES customers(customer_id);
ALTER TABLE store_vouchers ADD COLUMN IF NOT EXISTS reward_survey_id BIGINT REFERENCES survey_definitions(id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_survey_reward_customer ON store_vouchers(reward_survey_id,owner_customer_id);
ALTER TABLE survey_definitions ADD COLUMN IF NOT EXISTS reward_enabled BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE survey_definitions ADD COLUMN IF NOT EXISTS reward_type VARCHAR(255);
ALTER TABLE survey_definitions ADD COLUMN IF NOT EXISTS reward_value NUMERIC(12,2);
ALTER TABLE survey_definitions ADD COLUMN IF NOT EXISTS reward_minimum NUMERIC(12,2);
ALTER TABLE survey_definitions ADD COLUMN IF NOT EXISTS reward_maximum NUMERIC(12,2);
ALTER TABLE survey_definitions ADD COLUMN IF NOT EXISTS reward_days INTEGER;
COMMIT;

BEGIN;
CREATE TABLE IF NOT EXISTS suppliers (
 id BIGSERIAL PRIMARY KEY, code VARCHAR(40) NOT NULL UNIQUE, name VARCHAR(150) NOT NULL,
 email VARCHAR(255), phone VARCHAR(30), address VARCHAR(1000), notes VARCHAR(4000),
 active BOOLEAN NOT NULL DEFAULT TRUE, created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_supplier_code_ci ON suppliers(upper(code));
ALTER TABLE products ADD COLUMN IF NOT EXISTS supplier_id BIGINT REFERENCES suppliers(id);
ALTER TABLE survey_definitions ADD COLUMN IF NOT EXISTS audience VARCHAR(255) NOT NULL DEFAULT 'ALL';
CREATE TABLE IF NOT EXISTS survey_recipients (
 survey_id BIGINT NOT NULL REFERENCES survey_definitions(id), customer_id BIGINT NOT NULL REFERENCES customers(customer_id), PRIMARY KEY(survey_id,customer_id)
);
CREATE TABLE IF NOT EXISTS survey_notified_customers (
 survey_id BIGINT NOT NULL REFERENCES survey_definitions(id), customer_id BIGINT NOT NULL REFERENCES customers(customer_id), PRIMARY KEY(survey_id,customer_id)
);
-- Expand legacy role/audience-only checks, without dropping unrelated constraints.
DO $$ DECLARE item RECORD; BEGIN
 FOR item IN SELECT conname FROM pg_constraint WHERE conrelid='customers'::regclass AND contype='c'
 AND conkey=ARRAY[(SELECT attnum FROM pg_attribute WHERE attrelid='customers'::regclass AND attname='role')]::smallint[]
 LOOP EXECUTE format('ALTER TABLE customers DROP CONSTRAINT %I',item.conname); END LOOP;
 ALTER TABLE customers ADD CONSTRAINT customers_portal_role_check CHECK (role IN ('CUSTOMER','ADMIN','MANAGER_HR','MANAGER_WAREHOUSE','MANAGER_SALES','EMPLOYEE'));
 FOR item IN SELECT conname FROM pg_constraint WHERE conrelid='refresh_tokens'::regclass AND contype='c'
 AND conkey=ARRAY[(SELECT attnum FROM pg_attribute WHERE attrelid='refresh_tokens'::regclass AND attname='audience')]::smallint[]
 LOOP EXECUTE format('ALTER TABLE refresh_tokens DROP CONSTRAINT %I',item.conname); END LOOP;
 ALTER TABLE refresh_tokens ADD CONSTRAINT refresh_portal_audience_check CHECK (audience IN ('CUSTOMER','ADMIN','MANAGER_HR','MANAGER_WAREHOUSE','MANAGER_SALES','EMPLOYEE'));
END $$;
COMMIT;

-- Internal portal operation history. Account deletion never cascades into this history.
BEGIN;
CREATE TABLE IF NOT EXISTS audit_logs (
 id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
 actor_id BIGINT NOT NULL,actor_name VARCHAR(150) NOT NULL,actor_role VARCHAR(20) NOT NULL,
 action VARCHAR(40) NOT NULL,entity_type VARCHAR(40) NOT NULL,target_id BIGINT NOT NULL,
 before_data TEXT NOT NULL,after_data TEXT NOT NULL,created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_audit_created ON audit_logs(created_at,id);
CREATE INDEX IF NOT EXISTS idx_audit_actor_role ON audit_logs(actor_role,created_at);
-- Payment collection and review state remain operational; refunds are no longer modeled here.
ALTER TABLE orders ADD COLUMN IF NOT EXISTS cod_collected_amount NUMERIC(15,2) CHECK (cod_collected_amount >= 0);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS cod_collected_at TIMESTAMPTZ;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS cod_collected_by BIGINT;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS cod_collection_note VARCHAR(1000);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS payment_review_required BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS payment_review_reason VARCHAR(120);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS payment_review_at TIMESTAMPTZ;
CREATE INDEX IF NOT EXISTS idx_orders_payment_review ON orders(payment_review_required,order_id);
CREATE INDEX IF NOT EXISTS idx_orders_abandoned ON orders(expires_at,order_id)
    WHERE payment_method='PAYOS' AND status IN ('PENDING','PENDING_PAYMENT') AND payment_status IN ('PENDING','EXPIRED','FAILED','CANCELLED');
ALTER TABLE store_vouchers ADD COLUMN IF NOT EXISTS per_customer_limit INTEGER
    CHECK (per_customer_limit IS NULL OR per_customer_limit > 0);
CREATE INDEX IF NOT EXISTS idx_voucher_customer_active ON voucher_usages(voucher_id,order_id)
    WHERE released_at IS NULL;

-- Posted inventory receipts provide a traceable source for supplier purchase costs.
CREATE TABLE IF NOT EXISTS stock_receipts (
    id BIGSERIAL PRIMARY KEY,
    receipt_code VARCHAR(40) NOT NULL UNIQUE,
    supplier_id BIGINT NOT NULL REFERENCES suppliers(id),
    supplier_code VARCHAR(40) NOT NULL,
    supplier_name VARCHAR(150) NOT NULL,
    received_at TIMESTAMPTZ NOT NULL,
    status VARCHAR(10) NOT NULL DEFAULT 'POSTED' CHECK (status IN ('POSTED')),
    total_cost NUMERIC(15,2) NOT NULL CHECK (total_cost >= 0),
    note VARCHAR(2000),
    created_by BIGINT REFERENCES customers(customer_id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_stock_receipts_received_at ON stock_receipts(received_at DESC,id DESC);
CREATE INDEX IF NOT EXISTS idx_stock_receipts_supplier ON stock_receipts(supplier_id,received_at DESC);

CREATE TABLE IF NOT EXISTS stock_receipt_items (
    id BIGSERIAL PRIMARY KEY,
    receipt_id BIGINT NOT NULL REFERENCES stock_receipts(id) ON DELETE RESTRICT,
    product_id BIGINT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    product_name VARCHAR(150) NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    unit_cost NUMERIC(15,2) NOT NULL CHECK (unit_cost >= 0),
    line_total NUMERIC(15,2) NOT NULL CHECK (line_total >= 0)
);
CREATE INDEX IF NOT EXISTS idx_stock_receipt_items_receipt ON stock_receipt_items(receipt_id,id);
CREATE INDEX IF NOT EXISTS idx_stock_receipt_items_product ON stock_receipt_items(product_id,receipt_id);

CREATE TABLE IF NOT EXISTS promotion_campaigns (
    id BIGSERIAL PRIMARY KEY,
    campaign_code VARCHAR(40) NOT NULL UNIQUE,
    name VARCHAR(150) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    CONSTRAINT chk_promotion_campaign_dates CHECK (end_date >= start_date)
);

CREATE TABLE IF NOT EXISTS promotion_product_rules (
    id BIGSERIAL PRIMARY KEY,
    campaign_id BIGINT NOT NULL REFERENCES promotion_campaigns(id) ON DELETE CASCADE,
    product_id BIGINT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    discount_percent NUMERIC(5,2) NOT NULL CHECK (discount_percent > 0 AND discount_percent <= 100),
    quantity_limit INTEGER CHECK (quantity_limit IS NULL OR quantity_limit > 0),
    used_quantity INTEGER NOT NULL DEFAULT 0 CHECK (used_quantity >= 0),
    CONSTRAINT uq_promotion_product_rule UNIQUE(campaign_id,product_id)
);

CREATE TABLE IF NOT EXISTS promotion_invoice_rules (
    max_discount_amount NUMERIC(15,2) CHECK (max_discount_amount > 0),
    id BIGSERIAL PRIMARY KEY,
    campaign_id BIGINT NOT NULL REFERENCES promotion_campaigns(id) ON DELETE CASCADE,
    minimum_invoice_amount NUMERIC(15,2) NOT NULL CHECK (minimum_invoice_amount >= 0),
    discount_percent NUMERIC(5,2) NOT NULL CHECK (discount_percent > 0 AND discount_percent <= 100),
    tier_name VARCHAR(60),
    CONSTRAINT uq_promotion_invoice_rule UNIQUE(campaign_id,minimum_invoice_amount)
);

CREATE TABLE IF NOT EXISTS promotion_voucher_rules (
    id BIGSERIAL PRIMARY KEY,
    campaign_id BIGINT NOT NULL REFERENCES promotion_campaigns(id) ON DELETE CASCADE,
    voucher_id BIGINT NOT NULL REFERENCES store_vouchers(id) ON DELETE RESTRICT,
    discount_percent NUMERIC(5,2) NOT NULL CHECK (discount_percent > 0 AND discount_percent <= 100),
    CONSTRAINT uq_promotion_voucher_rule UNIQUE(campaign_id,voucher_id)
);
CREATE INDEX IF NOT EXISTS idx_promotion_campaign_dates ON promotion_campaigns(start_date,end_date);

CREATE TABLE IF NOT EXISTS promotion_invoice_presets (
    max_discount_amount NUMERIC(15,2) CHECK (max_discount_amount > 0),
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
    product_rule_id BIGINT REFERENCES promotion_product_rules(id) ON DELETE SET NULL,
    applied_quantity INTEGER NOT NULL DEFAULT 0,
    released_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_order_promotion_details_order ON order_promotion_details(order_id, id);
COMMIT;

-- HR and employee self-service tables for a fresh installation.
-- Enable employee sessions in the shared Manager portal and add HR records.
-- Apply only after migrations 001-024; back up the database first.
BEGIN;

ALTER TABLE refresh_tokens DROP CONSTRAINT IF EXISTS refresh_portal_audience_check;
ALTER TABLE refresh_tokens
    ADD CONSTRAINT refresh_portal_audience_check
    CHECK (audience IN ('CUSTOMER', 'ADMIN', 'MANAGER_HR', 'MANAGER_WAREHOUSE', 'MANAGER_SALES', 'EMPLOYEE'));

CREATE TABLE IF NOT EXISTS employee_profiles (
    employee_id BIGINT PRIMARY KEY REFERENCES customers(customer_id) ON DELETE RESTRICT,
    employee_code VARCHAR(40) NOT NULL,
    education_level VARCHAR(120),
    job_title VARCHAR(150) NOT NULL,
    permission_profile VARCHAR(20) NOT NULL DEFAULT 'STAFF'
        CHECK (permission_profile IN ('STAFF', 'TEAM_LEAD')),
    employment_status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
        CHECK (employment_status IN ('ACTIVE', 'RESIGNED', 'TERMINATED')),
    hire_date DATE NOT NULL,
    resignation_date DATE,
    monthly_base_salary NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (monthly_base_salary >= 0),
    insurance_salary_base NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (insurance_salary_base >= 0),
    reports_to_employee_id BIGINT REFERENCES employee_profiles(employee_id) ON DELETE SET NULL,
    emergency_contact_name VARCHAR(150),
    emergency_contact_phone VARCHAR(40),
    emergency_contact_relationship VARCHAR(80),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_employee_resignation_date
        CHECK (resignation_date IS NULL OR resignation_date >= hire_date)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_employee_profiles_code ON employee_profiles(employee_code);
CREATE INDEX IF NOT EXISTS idx_employee_profiles_manager ON employee_profiles(reports_to_employee_id);
CREATE INDEX IF NOT EXISTS idx_employee_profiles_status ON employee_profiles(employment_status, hire_date);

-- Older EMPLOYEE accounts were directory-only. Preserve them and backfill the
-- minimum profile data needed for HR to complete their records.
INSERT INTO employee_profiles(employee_id, employee_code, job_title, permission_profile,
                              employment_status, hire_date, resignation_date)
SELECT c.customer_id,
       'EMP-' || c.customer_id,
       'Nhân viên',
       'STAFF',
       CASE WHEN c.deleted_at IS NULL THEN 'ACTIVE' ELSE 'TERMINATED' END,
       c.created_at::date,
       CASE WHEN c.deleted_at IS NULL THEN NULL ELSE c.deleted_at::date END
FROM customers c
WHERE c.role = 'EMPLOYEE'
  AND NOT EXISTS (
      SELECT 1 FROM employee_profiles ep WHERE ep.employee_id = c.customer_id
  );

CREATE TABLE IF NOT EXISTS employee_leave_requests (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    employee_id BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE RESTRICT,
    request_type VARCHAR(20) NOT NULL
        CHECK (request_type IN ('ANNUAL', 'SICK', 'MATERNITY', 'RESIGNATION')),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    employee_note VARCHAR(4000),
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED', 'WITHDRAWN')),
    reviewed_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    reviewer_note VARCHAR(4000),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_employee_leave_dates CHECK (end_date >= start_date)
);
CREATE INDEX IF NOT EXISTS idx_employee_leave_employee_date
    ON employee_leave_requests(employee_id, start_date DESC, id DESC);
CREATE INDEX IF NOT EXISTS idx_employee_leave_status_date
    ON employee_leave_requests(status, start_date, end_date);

CREATE TABLE IF NOT EXISTS employee_attendance (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    employee_id BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE RESTRICT,
    attendance_date DATE NOT NULL,
    attendance_status VARCHAR(24) NOT NULL
        CHECK (attendance_status IN ('WORKED', 'PAID_LEAVE', 'SICK_LEAVE', 'MATERNITY_LEAVE',
                                     'UNPAID_LEAVE', 'PUBLIC_HOLIDAY', 'ABSENT')),
    day_fraction NUMERIC(2,1) NOT NULL DEFAULT 1 CHECK (day_fraction IN (0, 0.5, 1)),
    paid_equivalent_days NUMERIC(2,1) NOT NULL DEFAULT 0
        CHECK (paid_equivalent_days IN (0, 0.5, 1) AND paid_equivalent_days <= day_fraction),
    overtime_normal_hours NUMERIC(7,2) NOT NULL DEFAULT 0 CHECK (overtime_normal_hours >= 0),
    overtime_rest_day_hours NUMERIC(7,2) NOT NULL DEFAULT 0 CHECK (overtime_rest_day_hours >= 0),
    overtime_holiday_hours NUMERIC(7,2) NOT NULL DEFAULT 0 CHECK (overtime_holiday_hours >= 0),
    overtime_night_hours NUMERIC(7,2) NOT NULL DEFAULT 0 CHECK (overtime_night_hours >= 0),
    overtime_night_normal_hours NUMERIC(7,2) NOT NULL DEFAULT 0 CHECK (overtime_night_normal_hours >= 0),
    overtime_night_rest_day_hours NUMERIC(7,2) NOT NULL DEFAULT 0 CHECK (overtime_night_rest_day_hours >= 0),
    overtime_night_holiday_hours NUMERIC(7,2) NOT NULL DEFAULT 0 CHECK (overtime_night_holiday_hours >= 0),
    note VARCHAR(2000),
    recorded_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_employee_attendance_day UNIQUE (employee_id, attendance_date)
);
CREATE INDEX IF NOT EXISTS idx_employee_attendance_date_employee
    ON employee_attendance(attendance_date, employee_id);

CREATE TABLE IF NOT EXISTS employee_payroll_periods (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    period_year INTEGER NOT NULL CHECK (period_year BETWEEN 2000 AND 2100),
    period_month INTEGER NOT NULL CHECK (period_month BETWEEN 1 AND 12),
    standard_paid_workdays NUMERIC(4,1) NOT NULL CHECK (standard_paid_workdays >= 0),
    status VARCHAR(20) NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN ('DRAFT', 'REVIEWED', 'PUBLISHED')),
    created_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    reviewed_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    published_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    reviewed_at TIMESTAMPTZ,
    published_at TIMESTAMPTZ,
    CONSTRAINT uq_employee_payroll_period UNIQUE(period_year, period_month)
);

CREATE TABLE IF NOT EXISTS employee_payslips (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    payroll_period_id BIGINT NOT NULL REFERENCES employee_payroll_periods(id) ON DELETE RESTRICT,
    employee_id BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE RESTRICT,
    revision INTEGER NOT NULL DEFAULT 1 CHECK (revision > 0),
    status VARCHAR(20) NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN ('DRAFT', 'REVIEWED', 'PUBLISHED')),
    contracted_monthly_salary NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (contracted_monthly_salary >= 0),
    insurance_salary_base NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (insurance_salary_base >= 0),
    paid_equivalent_days NUMERIC(4,1) NOT NULL DEFAULT 0 CHECK (paid_equivalent_days >= 0),
    gross_earnings NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (gross_earnings >= 0),
    separate_benefits NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (separate_benefits >= 0),
    employee_deductions NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (employee_deductions >= 0),
    employer_contributions NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (employer_contributions >= 0),
    take_home_pay NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK (take_home_pay >= 0),
    source_snapshot JSONB NOT NULL DEFAULT '{}'::jsonb,
    replaces_payslip_id BIGINT REFERENCES employee_payslips(id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    published_at TIMESTAMPTZ
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_employee_payslip_period
    ON employee_payslips(employee_id, payroll_period_id, revision);
CREATE INDEX IF NOT EXISTS idx_employee_payslip_period_status
    ON employee_payslips(payroll_period_id, status, employee_id);

CREATE TABLE IF NOT EXISTS employee_payroll_lines (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    payslip_id BIGINT NOT NULL REFERENCES employee_payslips(id) ON DELETE RESTRICT,
    line_type VARCHAR(20) NOT NULL
        CHECK (line_type IN ('EARNING', 'BENEFIT', 'DEDUCTION', 'EMPLOYER_COST')),
    code VARCHAR(60) NOT NULL,
    description VARCHAR(500) NOT NULL,
    quantity NUMERIC(12,3),
    rate NUMERIC(15,4),
    amount NUMERIC(15,2) NOT NULL CHECK (amount >= 0),
    display_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_employee_payroll_lines_payslip
    ON employee_payroll_lines(payslip_id, display_order, id);

CREATE TABLE IF NOT EXISTS hr_payroll_settings (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    setting_key VARCHAR(100) NOT NULL,
    effective_from DATE NOT NULL,
    effective_to DATE,
    setting_value JSONB NOT NULL,
    note VARCHAR(2000),
    updated_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_hr_payroll_settings_dates CHECK (effective_to IS NULL OR effective_to > effective_from)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_hr_payroll_setting_effective
    ON hr_payroll_settings(setting_key, effective_from);
CREATE INDEX IF NOT EXISTS idx_hr_payroll_setting_lookup
    ON hr_payroll_settings(setting_key, effective_from DESC, effective_to);

COMMIT;

-- Add raw-material inventory, production, finished-goods transfers, and stock history.
-- Apply after migrations 001-025; back up the database before running.
BEGIN;

ALTER TABLE employee_profiles
    ADD COLUMN IF NOT EXISTS work_area VARCHAR(20) NOT NULL DEFAULT 'GENERAL';
ALTER TABLE employee_profiles
    ALTER COLUMN work_area SET DEFAULT 'GENERAL';
UPDATE employee_profiles SET work_area = 'GENERAL' WHERE work_area IS NULL;
ALTER TABLE employee_profiles
    ALTER COLUMN work_area SET NOT NULL;
DO $$ BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'employee_profiles'::regclass
          AND conname = 'chk_employee_profiles_work_area'
    ) THEN
        ALTER TABLE employee_profiles
            ADD CONSTRAINT chk_employee_profiles_work_area
            CHECK (work_area IN ('GENERAL', 'SALES', 'WAREHOUSE'));
    END IF;
END $$;
CREATE INDEX IF NOT EXISTS idx_employee_profiles_work_area_status
    ON employee_profiles(work_area, employment_status, employee_id);

CREATE TABLE IF NOT EXISTS raw_materials (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(150) NOT NULL,
    unit VARCHAR(24) NOT NULL,
    available_quantity NUMERIC(15,3) NOT NULL DEFAULT 0,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_raw_material_available_nonnegative CHECK (available_quantity >= 0),
    CONSTRAINT chk_raw_material_code_nonblank CHECK (length(trim(code)) > 0),
    CONSTRAINT chk_raw_material_name_nonblank CHECK (length(trim(name)) > 0),
    CONSTRAINT chk_raw_material_unit_nonblank CHECK (length(trim(unit)) > 0)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_raw_material_code_ci ON raw_materials(upper(code));
CREATE INDEX IF NOT EXISTS idx_raw_materials_active_name ON raw_materials(active, lower(name), id);

CREATE TABLE IF NOT EXISTS raw_material_receipts (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    receipt_code VARCHAR(40) NOT NULL UNIQUE,
    supplier_id BIGINT NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
    supplier_code VARCHAR(40) NOT NULL,
    supplier_name VARCHAR(150) NOT NULL,
    received_at TIMESTAMPTZ NOT NULL,
    status VARCHAR(10) NOT NULL DEFAULT 'POSTED' CHECK (status IN ('POSTED')),
    total_cost NUMERIC(15,2) NOT NULL CHECK (total_cost >= 0),
    note VARCHAR(2000),
    created_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_raw_material_receipts_received
    ON raw_material_receipts(received_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS idx_raw_material_receipts_supplier
    ON raw_material_receipts(supplier_id, received_at DESC, id DESC);

CREATE TABLE IF NOT EXISTS raw_material_receipt_items (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    receipt_id BIGINT NOT NULL REFERENCES raw_material_receipts(id) ON DELETE RESTRICT,
    material_id BIGINT NOT NULL REFERENCES raw_materials(id) ON DELETE RESTRICT,
    material_code VARCHAR(40) NOT NULL,
    material_name VARCHAR(150) NOT NULL,
    unit VARCHAR(24) NOT NULL,
    quantity NUMERIC(15,3) NOT NULL CHECK (quantity > 0),
    unit_cost NUMERIC(15,2) NOT NULL CHECK (unit_cost >= 0),
    line_total NUMERIC(15,2) NOT NULL CHECK (line_total >= 0),
    CONSTRAINT uq_raw_material_receipt_item UNIQUE (receipt_id, material_id)
);
CREATE INDEX IF NOT EXISTS idx_raw_material_receipt_items_receipt
    ON raw_material_receipt_items(receipt_id, id);
CREATE INDEX IF NOT EXISTS idx_raw_material_receipt_items_material
    ON raw_material_receipt_items(material_id, receipt_id);

CREATE TABLE IF NOT EXISTS product_recipes (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    product_id BIGINT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    version INTEGER NOT NULL CHECK (version > 0),
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_product_recipe_version UNIQUE (product_id, version)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_product_recipe_active
    ON product_recipes(product_id) WHERE active;
CREATE INDEX IF NOT EXISTS idx_product_recipes_product_version
    ON product_recipes(product_id, version DESC);

CREATE TABLE IF NOT EXISTS product_recipe_items (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    recipe_id BIGINT NOT NULL REFERENCES product_recipes(id) ON DELETE RESTRICT,
    material_id BIGINT NOT NULL REFERENCES raw_materials(id) ON DELETE RESTRICT,
    material_code VARCHAR(40) NOT NULL,
    material_name VARCHAR(150) NOT NULL,
    unit VARCHAR(24) NOT NULL,
    quantity_per_product NUMERIC(15,3) NOT NULL CHECK (quantity_per_product > 0),
    CONSTRAINT uq_product_recipe_material UNIQUE (recipe_id, material_id)
);
CREATE INDEX IF NOT EXISTS idx_product_recipe_items_recipe ON product_recipe_items(recipe_id, id);
CREATE INDEX IF NOT EXISTS idx_product_recipe_items_material ON product_recipe_items(material_id, recipe_id);

CREATE TABLE IF NOT EXISTS production_plans (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    plan_code VARCHAR(40) NOT NULL UNIQUE,
    product_id BIGINT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    recipe_id BIGINT NOT NULL REFERENCES product_recipes(id) ON DELETE RESTRICT,
    target_quantity INTEGER NOT NULL CHECK (target_quantity > 0),
    completed_quantity INTEGER NOT NULL DEFAULT 0 CHECK (completed_quantity >= 0),
    assigned_employee_id BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE RESTRICT,
    due_date DATE,
    status VARCHAR(20) NOT NULL DEFAULT 'PLANNED'
        CHECK (status IN ('PLANNED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED')),
    note VARCHAR(2000),
    created_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    closed_at TIMESTAMPTZ,
    CONSTRAINT chk_production_plan_completed_target CHECK (completed_quantity <= target_quantity)
);
CREATE INDEX IF NOT EXISTS idx_production_plans_employee_status_due
    ON production_plans(assigned_employee_id, status, due_date, id);
CREATE INDEX IF NOT EXISTS idx_production_plans_status_created
    ON production_plans(status, created_at DESC, id DESC);

CREATE TABLE IF NOT EXISTS production_plan_materials (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    plan_id BIGINT NOT NULL REFERENCES production_plans(id) ON DELETE RESTRICT,
    material_id BIGINT NOT NULL REFERENCES raw_materials(id) ON DELETE RESTRICT,
    material_code VARCHAR(40) NOT NULL,
    material_name VARCHAR(150) NOT NULL,
    unit VARCHAR(24) NOT NULL,
    quantity_per_product NUMERIC(15,3) NOT NULL CHECK (quantity_per_product > 0),
    required_quantity NUMERIC(15,3) NOT NULL CHECK (required_quantity > 0),
    allocated_quantity NUMERIC(15,3) NOT NULL DEFAULT 0 CHECK (allocated_quantity >= 0),
    consumed_quantity NUMERIC(15,3) NOT NULL DEFAULT 0 CHECK (consumed_quantity >= 0),
    returned_quantity NUMERIC(15,3) NOT NULL DEFAULT 0 CHECK (returned_quantity >= 0),
    CONSTRAINT uq_production_plan_material UNIQUE (plan_id, material_id),
    CONSTRAINT chk_production_plan_material_allocation
        CHECK (allocated_quantity >= consumed_quantity + returned_quantity)
);
CREATE INDEX IF NOT EXISTS idx_production_plan_materials_material
    ON production_plan_materials(material_id, plan_id);

CREATE TABLE IF NOT EXISTS material_issue_requests (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    request_code VARCHAR(40) NOT NULL UNIQUE,
    plan_id BIGINT NOT NULL REFERENCES production_plans(id) ON DELETE RESTRICT,
    employee_id BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE RESTRICT,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
    employee_note VARCHAR(2000),
    requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    decided_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    decided_at TIMESTAMPTZ,
    decision_note VARCHAR(2000),
    CONSTRAINT chk_material_issue_decision CHECK (
        (status = 'PENDING' AND decided_at IS NULL) OR
        (status IN ('APPROVED', 'REJECTED') AND decided_at IS NOT NULL)
    )
);
CREATE INDEX IF NOT EXISTS idx_material_issue_requests_status_date
    ON material_issue_requests(status, requested_at, id);
CREATE INDEX IF NOT EXISTS idx_material_issue_requests_employee
    ON material_issue_requests(employee_id, requested_at DESC, id DESC);

CREATE TABLE IF NOT EXISTS material_issue_request_items (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    request_id BIGINT NOT NULL REFERENCES material_issue_requests(id) ON DELETE RESTRICT,
    plan_material_id BIGINT NOT NULL REFERENCES production_plan_materials(id) ON DELETE RESTRICT,
    quantity NUMERIC(15,3) NOT NULL CHECK (quantity > 0),
    CONSTRAINT uq_material_issue_request_item UNIQUE (request_id, plan_material_id)
);

CREATE TABLE IF NOT EXISTS production_runs (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    run_code VARCHAR(40) NOT NULL UNIQUE,
    plan_id BIGINT NOT NULL REFERENCES production_plans(id) ON DELETE RESTRICT,
    employee_id BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE RESTRICT,
    produced_quantity INTEGER NOT NULL CHECK (produced_quantity > 0),
    note VARCHAR(2000),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_production_runs_plan_date
    ON production_runs(plan_id, created_at, id);

CREATE TABLE IF NOT EXISTS production_run_consumptions (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    run_id BIGINT NOT NULL REFERENCES production_runs(id) ON DELETE RESTRICT,
    plan_material_id BIGINT NOT NULL REFERENCES production_plan_materials(id) ON DELETE RESTRICT,
    material_code VARCHAR(40) NOT NULL,
    material_name VARCHAR(150) NOT NULL,
    unit VARCHAR(24) NOT NULL,
    quantity NUMERIC(15,3) NOT NULL CHECK (quantity > 0),
    CONSTRAINT uq_production_run_consumption UNIQUE (run_id, plan_material_id)
);

CREATE TABLE IF NOT EXISTS material_returns (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    return_code VARCHAR(40) NOT NULL UNIQUE,
    plan_id BIGINT NOT NULL REFERENCES production_plans(id) ON DELETE RESTRICT,
    employee_id BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE RESTRICT,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
    employee_note VARCHAR(2000),
    requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    decided_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    decided_at TIMESTAMPTZ,
    decision_note VARCHAR(2000),
    CONSTRAINT chk_material_return_decision CHECK (
        (status = 'PENDING' AND decided_at IS NULL) OR
        (status IN ('APPROVED', 'REJECTED') AND decided_at IS NOT NULL)
    )
);
CREATE INDEX IF NOT EXISTS idx_material_returns_status_date
    ON material_returns(status, requested_at, id);

CREATE TABLE IF NOT EXISTS material_return_items (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    return_id BIGINT NOT NULL REFERENCES material_returns(id) ON DELETE RESTRICT,
    plan_material_id BIGINT NOT NULL REFERENCES production_plan_materials(id) ON DELETE RESTRICT,
    quantity NUMERIC(15,3) NOT NULL CHECK (quantity > 0),
    CONSTRAINT uq_material_return_item UNIQUE (return_id, plan_material_id)
);

CREATE TABLE IF NOT EXISTS finished_goods_issue_requests (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    request_code VARCHAR(40) NOT NULL UNIQUE,
    employee_id BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE RESTRICT,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
    employee_note VARCHAR(2000),
    requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    decided_by BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    decided_at TIMESTAMPTZ,
    decision_note VARCHAR(2000),
    CONSTRAINT chk_finished_goods_decision CHECK (
        (status = 'PENDING' AND decided_at IS NULL) OR
        (status IN ('APPROVED', 'REJECTED') AND decided_at IS NOT NULL)
    )
);
CREATE INDEX IF NOT EXISTS idx_finished_goods_issue_status_date
    ON finished_goods_issue_requests(status, requested_at, id);
CREATE INDEX IF NOT EXISTS idx_finished_goods_issue_employee
    ON finished_goods_issue_requests(employee_id, requested_at DESC, id DESC);

CREATE TABLE IF NOT EXISTS finished_goods_issue_request_items (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    request_id BIGINT NOT NULL REFERENCES finished_goods_issue_requests(id) ON DELETE RESTRICT,
    product_id BIGINT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    product_name VARCHAR(150) NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    CONSTRAINT uq_finished_goods_issue_item UNIQUE (request_id, product_id)
);

CREATE TABLE IF NOT EXISTS warehouse_finished_stock (
    product_id BIGINT PRIMARY KEY REFERENCES products(product_id) ON DELETE RESTRICT,
    quantity INTEGER NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_warehouse_finished_nonnegative CHECK (quantity >= 0)
);
INSERT INTO warehouse_finished_stock(product_id, quantity)
SELECT product_id, 0 FROM products
ON CONFLICT (product_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS inventory_movements (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    item_type VARCHAR(12) NOT NULL CHECK (item_type IN ('MATERIAL', 'PRODUCT')),
    item_id BIGINT NOT NULL,
    location VARCHAR(32) NOT NULL CHECK (location IN (
        'RAW_MATERIAL_AVAILABLE', 'PRODUCTION_ALLOCATED', 'FINISHED_WAREHOUSE', 'SELLABLE'
    )),
    scope_id BIGINT REFERENCES production_plans(id) ON DELETE RESTRICT,
    quantity_delta NUMERIC(15,3) NOT NULL,
    quantity_after NUMERIC(15,3) NOT NULL CHECK (quantity_after >= 0),
    movement_type VARCHAR(32) NOT NULL CHECK (movement_type IN (
        'OPENING', 'RAW_MATERIAL_RECEIPT', 'MATERIAL_ISSUE', 'PRODUCTION_CONSUMPTION',
        'MATERIAL_RETURN', 'PRODUCTION_OUTPUT', 'FINISHED_GOODS_TRANSFER',
        'PRODUCT_RECEIPT', 'SELLABLE_ADJUSTMENT', 'SALE_RESERVATION', 'SALE_RELEASE'
    )),
    reference_type VARCHAR(40) NOT NULL,
    reference_id BIGINT NOT NULL,
    actor_id BIGINT REFERENCES customers(customer_id) ON DELETE SET NULL,
    actor_name VARCHAR(150) NOT NULL,
    actor_role VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_inventory_movement_scope CHECK (
        (location = 'PRODUCTION_ALLOCATED' AND item_type = 'MATERIAL' AND scope_id IS NOT NULL)
        OR (location <> 'PRODUCTION_ALLOCATED' AND scope_id IS NULL)
    ),
    CONSTRAINT chk_inventory_movement_item_location CHECK (
        (item_type = 'MATERIAL' AND location IN ('RAW_MATERIAL_AVAILABLE', 'PRODUCTION_ALLOCATED'))
        OR (item_type = 'PRODUCT' AND location IN ('FINISHED_WAREHOUSE', 'SELLABLE'))
    ),
    CONSTRAINT chk_inventory_movement_delta CHECK (quantity_delta <> 0 OR movement_type = 'OPENING')
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_inventory_movement_reference
    ON inventory_movements(movement_type, reference_type, reference_id, item_type, item_id,
                           location, (COALESCE(scope_id, 0)));
CREATE INDEX IF NOT EXISTS idx_inventory_movements_period
    ON inventory_movements(created_at, location, item_type, item_id);
CREATE INDEX IF NOT EXISTS idx_inventory_movements_scope
    ON inventory_movements(scope_id, created_at, item_type, item_id)
    WHERE scope_id IS NOT NULL;

CREATE OR REPLACE FUNCTION reject_inventory_movement_mutation()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'inventory_movements is append-only; write a compensating movement instead';
END;
$$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS trg_inventory_movements_immutable ON inventory_movements;
CREATE TRIGGER trg_inventory_movements_immutable
    BEFORE UPDATE OR DELETE ON inventory_movements
    FOR EACH ROW EXECUTE FUNCTION reject_inventory_movement_mutation();

INSERT INTO inventory_movements(
    item_type, item_id, location, scope_id, quantity_delta, quantity_after,
    movement_type, reference_type, reference_id, actor_id, actor_name, actor_role, created_at
)
SELECT 'PRODUCT', p.product_id, 'SELLABLE', NULL, p.quantity_remaining,
       p.quantity_remaining, 'OPENING', 'MIGRATION_026_OPENING', p.product_id,
       NULL, 'System (migration opening balance)', 'SYSTEM', now()
FROM products p
ON CONFLICT DO NOTHING;

COMMIT;

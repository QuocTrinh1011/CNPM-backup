-- Dữ liệu mẫu cho website thời trang nam ANH LỚN SHOP.
-- Mật khẩu tài khoản mẫu là: password
-- CHỈ dùng cho local/demo; tuyệt đối không chạy seed này trên production.
-- Nếu lỡ nạp vào production, phải đổi mật khẩu của tất cả tài khoản mẫu ngay.

-- Guard requires psql; the documented psql invocation inherits this environment variable.
\set spring_profiles_active ''
\getenv spring_profiles_active SPRING_PROFILES_ACTIVE
SELECT coalesce(bool_or(lower(btrim(profile)) = 'prod'), false) AS active_prod
FROM regexp_split_to_table(:'spring_profiles_active', ',') AS profiles(profile)
\gset
\if :active_prod
\echo Refusing to load demo seed while SPRING_PROFILES_ACTIVE includes prod.
DO $$ BEGIN RAISE EXCEPTION 'Demo seed is disabled for the prod profile.'; END $$;
\quit
\endif

BEGIN;

-- Tương thích với database cũ còn cột products.stock.
-- Backend hiện dùng products.quantity_remaining nên chuyển dữ liệu tồn kho
-- trước khi chạy các câu lệnh seed bên dưới.
DO $$
DECLARE
    constraint_row RECORD;
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = current_schema()
          AND table_name = 'products'
          AND column_name = 'stock'
    ) THEN
        IF NOT EXISTS (
            SELECT 1
            FROM information_schema.columns
            WHERE table_schema = current_schema()
              AND table_name = 'products'
              AND column_name = 'quantity_remaining'
        ) THEN
            EXECUTE 'ALTER TABLE products ADD COLUMN quantity_remaining INTEGER';
        END IF;

        EXECUTE 'UPDATE products
                 SET quantity_remaining = COALESCE(quantity_remaining, stock, 0)';
        EXECUTE 'ALTER TABLE products ALTER COLUMN quantity_remaining SET DEFAULT 0';
        EXECUTE 'ALTER TABLE products ALTER COLUMN quantity_remaining SET NOT NULL';
        EXECUTE 'ALTER TABLE products DROP COLUMN stock';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = current_schema()
          AND table_name = 'customers'
          AND column_name = 'role'
    ) THEN
        EXECUTE 'UPDATE customers SET role = ''CUSTOMER'' WHERE role IS NULL';
        EXECUTE 'ALTER TABLE customers ALTER COLUMN role SET DEFAULT ''CUSTOMER''';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = current_schema()
          AND table_name = 'customers'
          AND column_name = 'locked'
    ) THEN
        EXECUTE 'UPDATE customers SET locked = FALSE WHERE locked IS NULL';
        EXECUTE 'ALTER TABLE customers ALTER COLUMN locked SET DEFAULT FALSE';
        EXECUTE 'ALTER TABLE customers ALTER COLUMN locked SET NOT NULL';
    END IF;

    IF to_regclass('public.survey_questions') IS NOT NULL
       AND to_regclass('public.surveys') IS NOT NULL THEN
        FOR constraint_row IN
            SELECT conname
            FROM pg_constraint
            WHERE conrelid = 'public.survey_questions'::regclass
              AND contype = 'f'
              AND confrelid = 'public.surveys'::regclass
        LOOP
            EXECUTE format('ALTER TABLE survey_questions DROP CONSTRAINT %I', constraint_row.conname);
        END LOOP;
    END IF;

    IF to_regclass('public.survey_responses') IS NOT NULL
       AND to_regclass('public.surveys') IS NOT NULL THEN
        FOR constraint_row IN
            SELECT conname
            FROM pg_constraint
            WHERE conrelid = 'public.survey_responses'::regclass
              AND contype = 'f'
              AND confrelid = 'public.surveys'::regclass
        LOOP
            EXECUTE format('ALTER TABLE survey_responses DROP CONSTRAINT %I', constraint_row.conname);
        END LOOP;
    END IF;
END $$;

INSERT INTO categories(name)
SELECT value
FROM (VALUES ('Áo khoác'), ('Áo thun'), ('Áo polo'), ('Quần')) AS seed(value)
WHERE NOT EXISTS (SELECT 1 FROM categories c WHERE c.name = seed.value);

INSERT INTO products(category_id, name, color, size, price, quantity_remaining, gender, description, material, sale_price, image_url, badge, featured, active)
SELECT c.category_id, seed.name, seed.color, seed.size, seed.price, seed.stock, 'NAM', seed.description, seed.material, seed.sale_price, seed.image_url, seed.badge, seed.featured, TRUE
FROM (VALUES
    ('Áo khoác', 'Áo khoác bomber Essential', 'Đen,Olive', 'M,L,XL', 899000::numeric, 24, 'Phom bomber gọn gàng, dễ phối cùng denim và sneaker cho những ngày thành thị.', 'Nylon chống gió', 699000::numeric, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-bomber-nam-allstar-form-regular_42576155b8f04664a169dc0e71518101_large.jpg', 'BÁN CHẠY', TRUE),
    ('Áo khoác', 'Áo khoác utility Field', 'Be,Xám', 'M,L,XL', 1199000::numeric, 16, 'Thiết kế nhiều túi với tinh thần workwear hiện đại, thực dụng nhưng vẫn nhẹ nhàng.', 'Canvas cotton', NULL, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-waypoint-form-regular__5__bed84fd58f6c4b1db2b4e48cc91e701f_large.jpg', 'MỚI', TRUE),
    ('Áo thun', 'Áo thun Heavyweight Signature', 'Trắng,Đen', 'S,M,L,XL', 399000::numeric, 40, 'Áo thun dày vừa, vai rơi tự nhiên và giữ dáng tốt sau nhiều lần mặc.', 'Cotton 280gsm', 299000::numeric, 'https://product.hstatic.net/1000360022/product/dsc02109_c9ae1601bac24dd19846b47acd42d0ae_large.jpg', 'MỚI', TRUE),
    ('Áo thun', 'Áo thun Graphic Đường phố', 'Xám,Đen', 'S,M,L,XL', 449000::numeric, 30, 'Một điểm nhấn đồ họa tiết chế cho tủ đồ cuối tuần.', 'Cotton compact', NULL, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-game-day-form-regular_b61c9fa6ada6443ab45dbe6ec8a1e545_grande.jpg', NULL, FALSE),
    ('Áo polo', 'Polo Knit Tối giản', 'Nâu,Đen', 'M,L,XL', 599000::numeric, 22, 'Cổ dệt tinh tế, bề mặt mềm và thoáng cho những dịp cần chỉn chu hơn.', 'Cotton knit', 499000::numeric, 'https://product.hstatic.net/1000360022/product/id-005381a_cb911ee4f1914356846cadc4e6a2b5cc.jpg', 'ƯU ĐÃI', TRUE),
    ('Áo polo', 'Polo Pique Everyday', 'Trắng,Navy', 'M,L,XL,XXL', 499000::numeric, 27, 'Mẫu polo nền tảng cho cả đi làm và những buổi gặp gỡ nhẹ nhàng.', 'Pique cotton', NULL, 'https://product.hstatic.net/1000360022/product/img_4344_bde7b54eb5914ec4b5e67c176c4be06f_large.jpg', NULL, FALSE),
    ('Quần', 'Quần relaxed denim Nhật', 'Indigo,Đen', '29,30,31,32,33,34', 799000::numeric, 18, 'Ống relaxed thoải mái, wash vừa đủ để mặc đẹp từ sáng đến tối.', 'Denim 12oz', 649000::numeric, 'https://cdn.hstatic.net/products/1000360022/quan-jean-nam-sieu-nhe-ong-suong-indigo-icon105-form-straight_78ccf6d5297a42cd8318e05e9345544f.jpg', 'BÁN CHẠY', TRUE),
    ('Quần', 'Quần tây suông Daily', 'Đen,Xám', '29,30,31,32,33,34', 749000::numeric, 20, 'Đường ly gọn và phom suông cân bằng cho nhịp sống linh hoạt.', 'Tropical wool blend', NULL, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-city-straight-form-straight__4__5748074e56b445f58aa001f63e541a33_large.jpg', NULL, FALSE),
    ('Áo khoác', 'Áo khoác dạ dáng dài Urban', 'Nâu,Đen', 'M,L,XL', 1399000::numeric, 14, 'Dáng dạ dài thanh lịch, tạo lớp hoàn thiện gọn gàng cho những ngày se lạnh.', 'Wool blend', 1099000::numeric, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-nam-da-lon-fireside-form-regular__2__2e52cdd8aa9446e99138b79debc2b2ab_large.jpg', 'MỚI', TRUE),
    ('Áo khoác', 'Áo khoác denim Trucker', 'Xanh denim,Đen', 'M,L,XL', 999000::numeric, 19, 'Áo khoác denim kinh điển với phom vừa, dễ kết hợp cùng áo thun và quần kaki.', 'Denim cotton', NULL, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-jeans-nam-skyfold-form-regular_7e741a9897ed4c4e8aa4f27ba6b6f35b_large.jpg', NULL, FALSE),
    ('Áo thun', 'Áo thun Relaxed Premium', 'Kem,Navy', 'S,M,L,XL,XXL', 479000::numeric, 35, 'Bề mặt mềm, phom relaxed thoáng và bảng màu dễ mặc mỗi ngày.', 'Cotton compact 240gsm', 379000::numeric, 'https://product.hstatic.net/1000360022/product/dsc02115_7ba8ed59166a4216b4b740b7cda0058c_large.jpg', 'ƯU ĐÃI', TRUE),
    ('Áo thun', 'Áo thun Essential Airy', 'Trắng,Xám', 'S,M,L,XL', 349000::numeric, 42, 'Thiết kế tối giản, nhẹ và thoáng cho những ngày di chuyển nhiều.', 'Cotton air', NULL, 'https://product.hstatic.net/1000360022/product/dsc02109_c9ae1601bac24dd19846b47acd42d0ae_large.jpg', NULL, FALSE),
    ('Áo polo', 'Polo dệt kim Merino Soft', 'Xám,Nâu', 'M,L,XL', 699000::numeric, 17, 'Bề mặt dệt kim mịn, cổ áo đứng dáng và cảm giác chỉn chu vừa đủ.', 'Cotton merino blend', 579000::numeric, 'https://product.hstatic.net/1000360022/product/dsc06204_c7b1670ba3724a87a8d577e27acd8904_large.jpg', 'MỚI', TRUE),
    ('Áo polo', 'Polo sọc nhỏ Weekend', 'Navy,Trắng', 'M,L,XL,XXL', 549000::numeric, 24, 'Sọc nhỏ tiết chế tạo điểm nhấn nhẹ cho những buổi dạo phố cuối tuần.', 'Pique cotton', NULL, 'https://product.hstatic.net/1000360022/product/dsc06202_ebf8fb42b1014c6e97845f90547ec887_large.jpg', NULL, FALSE),
    ('Quần', 'Quần cargo tapered Flex', 'Olive,Đen', '29,30,31,32,33,34', 849000::numeric, 21, 'Phom tapered linh hoạt, túi hộp gọn và chất vải co giãn nhẹ.', 'Cotton stretch twill', 699000::numeric, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-cargo-icondenim-icdn-tag_5c4bb2e4768d43bb82463cb948760ae5_large.png', 'BÁN CHẠY', TRUE),
    ('Quần', 'Quần short Tech Daily', 'Đen,Xám', 'M,L,XL', 499000::numeric, 29, 'Quần short nhẹ, nhanh khô và đủ gọn cho những ngày vận động trong thành phố.', 'Nylon stretch', NULL, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-minimal-luxe-form-regular-1_0f55bd47367e4f6481fd7f72f737f9e7_large.jpg', NULL, FALSE)
) AS seed(category_name, name, color, size, price, stock, description, material, sale_price, image_url, badge, featured)
JOIN categories c ON c.name = seed.category_name
WHERE NOT EXISTS (SELECT 1 FROM products p WHERE p.name = seed.name);

-- Reapply only the catalog photo fields for the seeded products. Match the
-- stable name and exact color list because products do not have a SKU column.
WITH seeded_galleries(category_name, product_name, expected_colors, default_color, color_images) AS (
    VALUES
        ('Áo khoác', 'Áo khoác bomber Essential', 'Đen,Olive', 'Đen', jsonb_build_object(
            'Đen', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-khoac-bomber-nam-allstar-form-regular_42576155b8f04664a169dc0e71518101_large.jpg'),
            'Olive', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-khoac-gio-nam-wind-guard-form-regular__6__97171ef15d96434488a7cc840193961d_large.jpg')
        )),
        ('Áo khoác', 'Áo khoác utility Field', 'Be,Xám', 'Be', jsonb_build_object(
            'Be', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-waypoint-form-regular__5__bed84fd58f6c4b1db2b4e48cc91e701f_large.jpg'),
            'Xám', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-khoac-gio-nam-wind-guard-form-regular__3__ca3bb5479af34b4d87b21bb2ece1de04_large.jpg')
        )),
        ('Áo thun', 'Áo thun Heavyweight Signature', 'Trắng,Đen', 'Trắng', jsonb_build_object(
            'Trắng', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc02109_c9ae1601bac24dd19846b47acd42d0ae_large.jpg'),
            'Đen', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc02105_c146a3f22b774fabbcddff026bf4bf5c_large.jpg')
        )),
        ('Áo thun', 'Áo thun Graphic Đường phố', 'Xám,Đen', 'Xám', jsonb_build_object(
            'Xám', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-thun-nam-game-day-form-regular_b61c9fa6ada6443ab45dbe6ec8a1e545_grande.jpg'),
            'Đen', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-thun-nam-brew-mates-form-boxy__4__2577baee3f6047959475b18ec7b0df92_large.jpg')
        )),
        ('Áo polo', 'Polo Knit Tối giản', 'Nâu,Đen', 'Nâu', jsonb_build_object(
            'Nâu', jsonb_build_array('https://product.hstatic.net/1000360022/product/id-005381a_cb911ee4f1914356846cadc4e6a2b5cc.jpg'),
            'Đen', jsonb_build_array('https://product.hstatic.net/1000360022/product/id-005378a_846077cdc2c34d4ebcd1a79bec0ebbd2.jpg')
        )),
        ('Áo polo', 'Polo Pique Everyday', 'Trắng,Navy', 'Trắng', jsonb_build_object(
            'Trắng', jsonb_build_array('https://product.hstatic.net/1000360022/product/img_4344_bde7b54eb5914ec4b5e67c176c4be06f_large.jpg'),
            'Navy', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc06202_ebf8fb42b1014c6e97845f90547ec887_large.jpg')
        )),
        ('Quần', 'Quần relaxed denim Nhật', 'Indigo,Đen', 'Indigo', jsonb_build_object(
            'Indigo', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/quan-jean-nam-sieu-nhe-ong-suong-indigo-icon105-form-straight_78ccf6d5297a42cd8318e05e9345544f.jpg'),
            'Đen', jsonb_build_array('https://product.hstatic.net/1000360022/product/anh_sp__qjid0226__doc__585f4729f8b544c19c0b8deeb6161d59_large.jpg')
        )),
        ('Quần', 'Quần tây suông Daily', 'Đen,Xám', 'Đen', jsonb_build_object(
            'Đen', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/quan-tay-nam-city-straight-form-straight__4__5748074e56b445f58aa001f63e541a33_large.jpg'),
            'Xám', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/qt_straight_fabedaf93961461788617ddebe47d586_large.jpg')
        )),
        ('Áo khoác', 'Áo khoác dạ dáng dài Urban', 'Nâu,Đen', 'Nâu', jsonb_build_object(
            'Nâu', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-khoac-nam-da-lon-fireside-form-regular__2__2e52cdd8aa9446e99138b79debc2b2ab_large.jpg'),
            'Đen', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-khoac-bomber-nam-allstar-form-regular_42576155b8f04664a169dc0e71518101_large.jpg')
        )),
        ('Áo khoác', 'Áo khoác denim Trucker', 'Xanh denim,Đen', 'Xanh denim', jsonb_build_object(
            'Xanh denim', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-khoac-jeans-nam-skyfold-form-regular_7e741a9897ed4c4e8aa4f27ba6b6f35b_large.jpg'),
            'Đen', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/ao-khoac-bomber-nam-allstar-form-regular_42576155b8f04664a169dc0e71518101_large.jpg')
        )),
        ('Áo thun', 'Áo thun Relaxed Premium', 'Kem,Navy', 'Kem', jsonb_build_object(
            'Kem', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc02115_7ba8ed59166a4216b4b740b7cda0058c_large.jpg'),
            'Navy', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc02112_99e1ce7f36cc417c9ae8686a429fb23c_large.jpg')
        )),
        ('Áo thun', 'Áo thun Essential Airy', 'Trắng,Xám', 'Trắng', jsonb_build_object(
            'Trắng', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc02109_c9ae1601bac24dd19846b47acd42d0ae_large.jpg'),
            'Xám', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc02110_0989f404efdf4c36b4e79574c1139cc9_large.jpg')
        )),
        ('Áo polo', 'Polo dệt kim Merino Soft', 'Xám,Nâu', 'Xám', jsonb_build_object(
            'Xám', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc06204_c7b1670ba3724a87a8d577e27acd8904_large.jpg'),
            'Nâu', jsonb_build_array('https://product.hstatic.net/1000360022/product/id-005381a_cb911ee4f1914356846cadc4e6a2b5cc.jpg')
        )),
        ('Áo polo', 'Polo sọc nhỏ Weekend', 'Navy,Trắng', 'Navy', jsonb_build_object(
            'Navy', jsonb_build_array('https://product.hstatic.net/1000360022/product/dsc06202_ebf8fb42b1014c6e97845f90547ec887_large.jpg'),
            'Trắng', jsonb_build_array('https://product.hstatic.net/1000360022/product/img_4344_bde7b54eb5914ec4b5e67c176c4be06f_large.jpg')
        )),
        ('Quần', 'Quần cargo tapered Flex', 'Olive,Đen', 'Olive', jsonb_build_object(
            'Olive', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/quan-kaki-cargo-icondenim-icdn-tag_5c4bb2e4768d43bb82463cb948760ae5_large.png'),
            'Đen', jsonb_build_array('https://product.hstatic.net/1000360022/product/quan-kaki-cargo-icondenim-icdn-tag__3__0b245c22f7bb47ba86edcff6c5aadcc4_large.jpg')
        )),
        ('Quần', 'Quần short Tech Daily', 'Đen,Xám', 'Đen', jsonb_build_object(
            'Đen', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/quan-short-nam-minimal-luxe-form-regular-1_0f55bd47367e4f6481fd7f72f737f9e7_large.jpg'),
            'Xám', jsonb_build_array('https://cdn.hstatic.net/products/1000360022/quan-short-nam-minimal-luxe-form-regular-06_1b9a47435d4c49878bbbd8c47dfd9121_large.jpg')
        ))
)
UPDATE products AS product
SET image_url = gallery.color_images -> gallery.default_color ->> 0,
    color_images = gallery.color_images
FROM seeded_galleries AS gallery
JOIN categories AS category ON category.name = gallery.category_name
WHERE product.category_id = category.category_id
  AND product.name = gallery.product_name
  AND product.color = gallery.expected_colors;

-- Seed products may be added after the migration's initial stock snapshot.
-- Record their opening sellable balance before demo sales and receipts change it.
INSERT INTO warehouse_finished_stock(product_id, quantity)
SELECT product_id, 0 FROM products
ON CONFLICT (product_id) DO NOTHING;

INSERT INTO inventory_movements(
    item_type, item_id, location, scope_id, quantity_delta, quantity_after,
    movement_type, reference_type, reference_id, actor_id, actor_name, actor_role, created_at
)
SELECT 'PRODUCT', p.product_id, 'SELLABLE', NULL, p.quantity_remaining,
       p.quantity_remaining, 'OPENING', 'SEED_OPENING', p.product_id,
       NULL, 'System (demo seed opening balance)', 'SYSTEM', now()
FROM products p
WHERE NOT EXISTS (
    SELECT 1 FROM inventory_movements m
    WHERE m.item_type = 'PRODUCT'
      AND m.item_id = p.product_id
      AND m.location = 'SELLABLE'
      AND m.movement_type = 'OPENING'
)
ON CONFLICT DO NOTHING;

INSERT INTO customers(email, full_name, phone, preferences, password_hash)
SELECT 'khachhang@example.com', 'Nguyễn Minh Khang', '0900000000', 'Phong cách tối giản, ưu tiên màu trung tính', '$2a$10$5e3JotDKvazJWuvExc/S3.FsD54I6dk65pTa4uk/TjYSt.YfenXmC'
WHERE NOT EXISTS (SELECT 1 FROM customers WHERE email = 'khachhang@example.com');

-- Admin login uses the same identity table as the application auth service.
UPDATE customers
SET email = 'admin@shop.com',
    password_hash = '$2a$10$5e3JotDKvazJWuvExc/S3.FsD54I6dk65pTa4uk/TjYSt.YfenXmC',
    role = 'ADMIN',
    locked = FALSE
WHERE email = 'admin@example.com'
  AND role = 'ADMIN';

UPDATE customers
SET full_name = 'Quản trị viên',
    password_hash = '$2a$10$5e3JotDKvazJWuvExc/S3.FsD54I6dk65pTa4uk/TjYSt.YfenXmC',
    role = 'ADMIN',
    locked = FALSE,
    lock_reason = NULL,
    deleted_at = NULL
WHERE lower(email) = 'admin@shop.com';

INSERT INTO customers(email, full_name, phone, preferences, password_hash, role)
SELECT 'admin@shop.com', 'Quản trị viên', NULL, NULL, '$2a$10$5e3JotDKvazJWuvExc/S3.FsD54I6dk65pTa4uk/TjYSt.YfenXmC', 'ADMIN'
WHERE NOT EXISTS (SELECT 1 FROM customers WHERE email = 'admin@shop.com');

-- Internal and employee test accounts: password is "password" (local/demo only).
-- This BCrypt hash was checked with Spring BCryptPasswordEncoder.
WITH demo_accounts(email, full_name, role) AS (
    VALUES
        ('manager.hr@shop.com', 'Quản lý nhân sự', 'MANAGER_HR'),
        ('manager.sales@shop.com', 'Quản lý bán hàng', 'MANAGER_SALES'),
        ('manager.warehouse@shop.com', 'Quản lý kho', 'MANAGER_WAREHOUSE'),
        ('qlnhansu@shop.com', 'Quản lý nhân sự', 'MANAGER_HR'),
        ('employee.directory@shop.com', 'Nhân viên tổng hợp', 'EMPLOYEE'),
        ('nvbh01@shop.com', 'Nhân viên bán hàng 01', 'EMPLOYEE'),
        ('nvbh02@shop.com', 'Nhân viên bán hàng 02', 'EMPLOYEE'),
        ('nvbh03@shop.com', 'Nhân viên bán hàng 03', 'EMPLOYEE'),
        ('nvkho01@shop.com', 'Nhân viên kho 01', 'EMPLOYEE'),
        ('nvkho02@shop.com', 'Nhân viên kho 02', 'EMPLOYEE'),
        ('nvkho03@shop.com', 'Nhân viên kho 03', 'EMPLOYEE')
)
UPDATE customers AS account
SET full_name = demo.full_name,
    password_hash = '$2a$10$5e3JotDKvazJWuvExc/S3.FsD54I6dk65pTa4uk/TjYSt.YfenXmC',
    role = demo.role,
    locked = FALSE,
    lock_reason = NULL,
    deleted_at = NULL
FROM demo_accounts AS demo
WHERE lower(account.email) = demo.email;

INSERT INTO customers(email, full_name, password_hash, role)
SELECT demo.email,
       demo.full_name,
       '$2a$10$5e3JotDKvazJWuvExc/S3.FsD54I6dk65pTa4uk/TjYSt.YfenXmC',
       demo.role
FROM (VALUES
    ('manager.hr@shop.com', 'Quản lý nhân sự', 'MANAGER_HR'),
    ('manager.sales@shop.com', 'Quản lý bán hàng', 'MANAGER_SALES'),
    ('manager.warehouse@shop.com', 'Quản lý kho', 'MANAGER_WAREHOUSE'),
    ('qlnhansu@shop.com', 'Quản lý nhân sự', 'MANAGER_HR'),
    ('employee.directory@shop.com', 'Nhân viên tổng hợp', 'EMPLOYEE'),
    ('nvbh01@shop.com', 'Nhân viên bán hàng 01', 'EMPLOYEE'),
    ('nvbh02@shop.com', 'Nhân viên bán hàng 02', 'EMPLOYEE'),
    ('nvbh03@shop.com', 'Nhân viên bán hàng 03', 'EMPLOYEE'),
    ('nvkho01@shop.com', 'Nhân viên kho 01', 'EMPLOYEE'),
    ('nvkho02@shop.com', 'Nhân viên kho 02', 'EMPLOYEE'),
    ('nvkho03@shop.com', 'Nhân viên kho 03', 'EMPLOYEE')
) AS demo(email, full_name, role)
WHERE NOT EXISTS (
    SELECT 1 FROM customers AS account WHERE lower(account.email) = demo.email
);

INSERT INTO employee_profiles(
    employee_id, employee_code, education_level, job_title, permission_profile,
    work_area, hire_date, monthly_base_salary, insurance_salary_base
)
SELECT account.customer_id,
       demo.employee_code,
       demo.education_level,
       demo.job_title,
       demo.permission_profile,
       demo.work_area,
       (current_date - demo.tenure_years * INTERVAL '1 year')::date,
       demo.monthly_base_salary,
       demo.insurance_salary_base
FROM customers AS account
JOIN (VALUES
    ('qlnhansu@shop.com', 'HR-001', 'Đại học', 'Quản lý nhân sự', 'STAFF', 'GENERAL', 3, 15000000, 15000000),
    ('employee.directory@shop.com', 'EMP-001', 'Cao đẳng', 'Nhân viên tổng hợp', 'STAFF', 'GENERAL', 2, 7500000, 7500000),
    ('nvbh01@shop.com', 'SALES-001', 'Cao đẳng', 'Nhân viên bán hàng', 'TEAM_LEAD', 'SALES', 3, 9500000, 9500000),
    ('nvbh02@shop.com', 'SALES-002', 'Trung cấp', 'Nhân viên bán hàng', 'STAFF', 'SALES', 2, 8500000, 8500000),
    ('nvbh03@shop.com', 'SALES-003', 'Trung cấp', 'Nhân viên bán hàng', 'STAFF', 'SALES', 1, 8500000, 8500000),
    ('nvkho01@shop.com', 'WAREHOUSE-001', 'Cao đẳng', 'Nhân viên kho', 'TEAM_LEAD', 'WAREHOUSE', 4, 10000000, 10000000),
    ('nvkho02@shop.com', 'WAREHOUSE-002', 'Trung cấp', 'Nhân viên kho', 'STAFF', 'WAREHOUSE', 2, 9000000, 9000000),
    ('nvkho03@shop.com', 'WAREHOUSE-003', 'Trung cấp', 'Nhân viên kho', 'STAFF', 'WAREHOUSE', 1, 9000000, 9000000)
) AS demo(email, employee_code, education_level, job_title, permission_profile, work_area, tenure_years, monthly_base_salary, insurance_salary_base)
  ON lower(account.email) = demo.email
ON CONFLICT (employee_id) DO UPDATE
SET employee_code = EXCLUDED.employee_code,
    education_level = EXCLUDED.education_level,
    job_title = EXCLUDED.job_title,
    permission_profile = EXCLUDED.permission_profile,
    work_area = EXCLUDED.work_area,
    hire_date = EXCLUDED.hire_date,
    monthly_base_salary = EXCLUDED.monthly_base_salary,
    insurance_salary_base = EXCLUDED.insurance_salary_base;

UPDATE employee_profiles AS subordinate
SET reports_to_employee_id = lead.employee_id
FROM employee_profiles AS lead
JOIN customers AS lead_account ON lead_account.customer_id = lead.employee_id
WHERE lead_account.email IN ('nvbh01@shop.com', 'nvkho01@shop.com')
  AND subordinate.employee_code IN ('SALES-002', 'SALES-003', 'WAREHOUSE-002', 'WAREHOUSE-003')
  AND ((subordinate.employee_code LIKE 'SALES-%' AND lead_account.email = 'nvbh01@shop.com')
    OR (subordinate.employee_code LIKE 'WAREHOUSE-%' AND lead_account.email = 'nvkho01@shop.com'));

UPDATE customers
SET password_hash = '$2a$10$5e3JotDKvazJWuvExc/S3.FsD54I6dk65pTa4uk/TjYSt.YfenXmC',
    locked = FALSE,
    lock_reason = NULL,
    deleted_at = NULL
WHERE lower(email) = 'khachhang@example.com';

INSERT INTO survey_definitions(title, description, status, starts_at)
SELECT 'Gu thời trang của bạn', 'Trả lời nhanh để ANH LỚN SHOP gợi ý những món đồ hợp với bạn hơn.', 'PUBLISHED', now()
WHERE NOT EXISTS (SELECT 1 FROM survey_definitions WHERE title = 'Gu thời trang của bạn');

UPDATE survey_definitions
SET description = 'Trả lời nhanh để ANH LỚN SHOP gợi ý những món đồ hợp với bạn hơn.'
WHERE title = 'Gu thời trang của bạn';

INSERT INTO store_vouchers(code, discount_type, discount_value, min_order_amount, usage_limit, active)
SELECT 'ANHLON10', 'PERCENTAGE', 10, 300000, 500, TRUE
WHERE NOT EXISTS (SELECT 1 FROM store_vouchers WHERE code = 'ANHLON10');

INSERT INTO survey_questions(survey_id, text, type, display_order, options_json, required)
SELECT s.id, q.text, q.type, q.display_order, q.options_json, TRUE
FROM survey_definitions s
CROSS JOIN (VALUES
    ('Bạn thường chọn phong cách nào?', 'SINGLE_CHOICE', 0, '["Tối giản","Năng động","Workwear","Smart casual"]'),
    ('Màu sắc bạn mặc nhiều nhất?', 'SINGLE_CHOICE', 1, '["Đen","Trắng","Navy","Màu trung tính"]')
) AS q(text, type, display_order, options_json)
WHERE s.title = 'Gu thời trang của bạn'
  AND NOT EXISTS (SELECT 1 FROM survey_questions existing WHERE existing.survey_id = s.id AND existing.display_order = q.display_order);

-- One campaign demonstrates product, invoice and voucher rule groups.
INSERT INTO promotion_campaigns(campaign_code, name, start_date, end_date)
SELECT 'DEMO-CTKM-01', 'Ưu đãi khách hàng tháng này', date_trunc('month', current_date)::date,
       (date_trunc('month', current_date) + interval '1 month' - interval '1 day')::date
WHERE NOT EXISTS (SELECT 1 FROM promotion_campaigns WHERE campaign_code = 'DEMO-CTKM-01');

INSERT INTO promotion_product_rules(campaign_id, product_id, discount_percent)
SELECT campaign.id, product.product_id, 10
FROM promotion_campaigns campaign
JOIN products product ON product.name = 'Polo Pique Everyday'
WHERE campaign.campaign_code = 'DEMO-CTKM-01'
ON CONFLICT (campaign_id, product_id) DO NOTHING;

INSERT INTO promotion_invoice_rules(campaign_id, minimum_invoice_amount, discount_percent)
SELECT id, 1000000, 5
FROM promotion_campaigns
WHERE campaign_code = 'DEMO-CTKM-01'
ON CONFLICT (campaign_id, minimum_invoice_amount) DO NOTHING;

INSERT INTO promotion_voucher_rules(campaign_id, voucher_id, discount_percent)
SELECT campaign.id, voucher.id, 10
FROM promotion_campaigns campaign
CROSS JOIN store_vouchers voucher
WHERE campaign.campaign_code = 'DEMO-CTKM-01'
  AND voucher.code = 'ANHLON10'
ON CONFLICT (campaign_id, voucher_id) DO NOTHING;

-- Default address for the sample customer.
INSERT INTO customer_addresses(
    customer_id, label, recipient_name, phone, address_line, ward, district, province, default_address
)
SELECT customer.customer_id, 'Nhà riêng', customer.full_name, '0900000000',
       '12 Nguyễn Văn Bảo', 'Phường 4', 'Gò Vấp', 'TP. Hồ Chí Minh', TRUE
FROM customers customer
WHERE customer.email = 'khachhang@example.com'
  AND NOT EXISTS (
      SELECT 1 FROM customer_addresses address
      WHERE address.customer_id = customer.customer_id AND address.label = 'Nhà riêng'
  );

-- Sample orders include delivered COD sales and one waiting COD order.
INSERT INTO orders(
    customer_id, order_code, total_amount, discount_amount, shipping_fee, created_at, updated_at,
    status, payment_status, payment_method, delivery_address, stock_released,
    cod_collected_at, cod_collected_amount, cod_collected_by, cod_collection_note
)
SELECT customer.customer_id, demo.order_code, demo.total_amount, 0, demo.shipping_fee,
       demo.created_at, now(), demo.status, 'COD', 'COD',
       '12 Nguyễn Văn Bảo, Phường 4, Gò Vấp, TP. Hồ Chí Minh', FALSE,
       demo.cod_collected_at, demo.cod_collected_amount, manager.customer_id, demo.cod_collection_note
FROM customers customer
CROSS JOIN customers manager
CROSS JOIN (VALUES
    (990000000001::bigint, 499000::numeric, 0::numeric, 'DELIVERED', now() - interval '2 hours', now() - interval '1 hour', 499000::numeric, 'Đã thu COD - dữ liệu demo'),
    (990000000002::bigint, 379000::numeric, 30000::numeric, 'DELIVERED', now() - interval '1 hour', now() - interval '30 minutes', 379000::numeric, 'Đã thu COD - dữ liệu demo'),
    (990000000003::bigint, 329000::numeric, 30000::numeric, 'PENDING', now(), NULL::timestamptz, NULL::numeric, NULL::text)
) AS demo(order_code, total_amount, shipping_fee, status, created_at, cod_collected_at, cod_collected_amount, cod_collection_note)
WHERE customer.email = 'khachhang@example.com'
  AND manager.email = 'manager.sales@shop.com'
  AND NOT EXISTS (SELECT 1 FROM orders existing WHERE existing.order_code = demo.order_code);

INSERT INTO order_items(order_id, product_id, quantity, unit_price, size, color)
SELECT orders.order_id, product.product_id, demo.quantity, demo.unit_price, demo.size, demo.color
FROM (VALUES
    (990000000001::bigint, 'Polo Pique Everyday', 1, 499000::numeric, 'L', 'Trắng'),
    (990000000002::bigint, 'Áo thun Essential Airy', 1, 349000::numeric, 'M', 'Trắng'),
    (990000000003::bigint, 'Áo thun Heavyweight Signature', 1, 299000::numeric, 'L', 'Đen')
) AS demo(order_code, product_name, quantity, unit_price, size, color)
JOIN orders ON orders.order_code = demo.order_code
JOIN products product ON product.name = demo.product_name
WHERE NOT EXISTS (
    SELECT 1 FROM order_items existing
    WHERE existing.order_id = orders.order_id
      AND existing.product_id = product.product_id
      AND coalesce(existing.size, '') = demo.size
      AND coalesce(existing.color, '') = demo.color
);

-- The seed orders reduce sellable stock and write to the append-only inventory ledger.
WITH seeded_sales AS (
    SELECT orders.order_id, item.product_id, sum(item.quantity)::integer AS quantity
    FROM orders
    JOIN order_items item ON item.order_id = orders.order_id
    WHERE orders.order_code IN (990000000001, 990000000002, 990000000003)
      AND NOT EXISTS (
          SELECT 1 FROM inventory_movements movement
          WHERE movement.movement_type = 'SALE_RESERVATION'
            AND movement.reference_type = 'SEED_ORDER'
            AND movement.reference_id = orders.order_id
            AND movement.item_type = 'PRODUCT'
            AND movement.item_id = item.product_id
            AND movement.location = 'SELLABLE'
      )
    GROUP BY orders.order_id, item.product_id
), updated_products AS (
    UPDATE products product
    SET quantity_remaining = product.quantity_remaining - sale.quantity,
        updated_at = now()
    FROM seeded_sales sale
    WHERE product.product_id = sale.product_id
      AND product.quantity_remaining >= sale.quantity
    RETURNING product.product_id, sale.order_id, sale.quantity, product.quantity_remaining
)
INSERT INTO inventory_movements(
    item_type, item_id, location, scope_id, quantity_delta, quantity_after,
    movement_type, reference_type, reference_id, actor_id, actor_name, actor_role, created_at
)
SELECT 'PRODUCT', updated.product_id, 'SELLABLE', NULL, -updated.quantity,
       updated.quantity_remaining, 'SALE_RESERVATION', 'SEED_ORDER', updated.order_id,
       customer.customer_id, customer.full_name, customer.role, now()
FROM updated_products updated
JOIN orders ON orders.order_id = updated.order_id
JOIN customers customer ON customer.customer_id = orders.customer_id
ON CONFLICT DO NOTHING;

INSERT INTO feedback(customer_id, product_id, order_id, content, rating, status, hidden, created_at)
SELECT customer.customer_id, product.product_id, orders.order_id,
       'Sản phẩm đúng mô tả, chất liệu mặc thoải mái. (Đánh giá demo)', 5, 'APPROVED', FALSE, now()
FROM customers customer
JOIN orders ON orders.order_code = 990000000001 AND orders.customer_id = customer.customer_id
JOIN products product ON product.name = 'Polo Pique Everyday'
WHERE customer.email = 'khachhang@example.com'
  AND NOT EXISTS (
      SELECT 1 FROM feedback existing
      WHERE existing.order_id = orders.order_id AND existing.product_id = product.product_id
  );

INSERT INTO survey_responses(customer_id, survey_id)
SELECT customer.customer_id, survey.id
FROM customers customer
CROSS JOIN survey_definitions survey
WHERE customer.email = 'khachhang@example.com'
  AND survey.title = 'Gu thời trang của bạn'
  AND NOT EXISTS (
      SELECT 1 FROM survey_responses existing
      WHERE existing.customer_id = customer.customer_id AND existing.survey_id = survey.id
  )
ON CONFLICT (customer_id, survey_id) DO NOTHING;

INSERT INTO survey_answers(response_id, question_id, answer)
SELECT response.id, question.id,
       CASE question.display_order WHEN 0 THEN 'Tối giản' ELSE 'Navy' END
FROM survey_responses response
JOIN customers customer ON customer.customer_id = response.customer_id
JOIN survey_definitions survey ON survey.id = response.survey_id
JOIN survey_questions question ON question.survey_id = survey.id
WHERE customer.email = 'khachhang@example.com'
  AND survey.title = 'Gu thời trang của bạn'
  AND NOT EXISTS (
      SELECT 1 FROM survey_answers existing
      WHERE existing.response_id = response.id AND existing.question_id = question.id
  );

INSERT INTO wishlists(customer_id, product_id)
SELECT customer.customer_id, product.product_id
FROM customers customer
CROSS JOIN products product
WHERE customer.email = 'khachhang@example.com'
  AND product.name = 'Áo khoác utility Field'
ON CONFLICT (customer_id, product_id) DO NOTHING;

INSERT INTO cart_items(customer_id, product_id, quantity, size, color)
SELECT customer.customer_id, product.product_id, 1, 'L', 'Đen'
FROM customers customer
CROSS JOIN products product
WHERE customer.email = 'khachhang@example.com'
  AND product.name = 'Áo thun Heavyweight Signature'
  AND NOT EXISTS (
      SELECT 1 FROM cart_items existing
      WHERE existing.customer_id = customer.customer_id
        AND existing.product_id = product.product_id
        AND coalesce(existing.size, '') = 'L'
        AND coalesce(existing.color, '') = 'Đen'
  );

INSERT INTO customer_notifications(customer_id, title, content, type, order_id, created_at)
SELECT orders.customer_id, 'Đơn hàng đã giao', 'Đơn hàng mẫu đã được giao thành công.', 'ORDER', orders.order_id, now()
FROM orders
WHERE orders.order_code = 990000000001
  AND NOT EXISTS (
      SELECT 1 FROM customer_notifications existing
      WHERE existing.customer_id = orders.customer_id
        AND existing.order_id = orders.order_id
        AND existing.title = 'Đơn hàng đã giao'
  );

-- Shared demo supplier used by product and raw-material receipts.
-- Keep an existing supplier record unchanged when the seed is re-run.
INSERT INTO suppliers(code, name, active)
VALUES ('NCC-COTTON-TL', 'Nhà cung cấp cotton Thành Long (demo)', TRUE)
ON CONFLICT DO NOTHING;

-- Link the product used by the admin product-detail demo to the seeded supplier.
-- Preserve any supplier already assigned by the user.
UPDATE products product
SET supplier_id = supplier.id
FROM suppliers supplier
WHERE product.name = 'Áo thun Relaxed Premium'
  AND product.supplier_id IS NULL
  AND supplier.code = 'NCC-COTTON-TL';

-- Product receipt: update sellable stock once and record a ledger movement.
INSERT INTO stock_receipts(receipt_code, supplier_id, supplier_code, supplier_name, received_at, status, total_cost, note, created_by)
SELECT 'PNH-DEMO-001', supplier.id, supplier.code, supplier.name, now(), 'POSTED', 6600000,
       'Phiếu nhập sản phẩm mẫu để kiểm thử.', manager.customer_id
FROM suppliers supplier
CROSS JOIN customers manager
WHERE supplier.code = 'NCC-COTTON-TL'
  AND manager.email = 'manager.warehouse@shop.com'
  AND NOT EXISTS (SELECT 1 FROM stock_receipts existing WHERE existing.receipt_code = 'PNH-DEMO-001');

INSERT INTO stock_receipt_items(receipt_id, product_id, product_name, quantity, unit_cost, line_total)
SELECT receipt.id, product.product_id, product.name, demo.quantity, demo.unit_cost, demo.line_total
FROM stock_receipts receipt
JOIN (VALUES
    ('Polo Pique Everyday', 10, 300000::numeric, 3000000::numeric),
    ('Áo thun Essential Airy', 20, 180000::numeric, 3600000::numeric)
) AS demo(product_name, quantity, unit_cost, line_total) ON TRUE
JOIN products product ON product.name = demo.product_name
WHERE receipt.receipt_code = 'PNH-DEMO-001'
  AND NOT EXISTS (
      SELECT 1 FROM stock_receipt_items existing
      WHERE existing.receipt_id = receipt.id AND existing.product_id = product.product_id
  );

WITH receipt_items AS (
    SELECT receipt.id AS receipt_id, item.product_id, item.quantity
    FROM stock_receipts receipt
    JOIN stock_receipt_items item ON item.receipt_id = receipt.id
    WHERE receipt.receipt_code = 'PNH-DEMO-001'
      AND NOT EXISTS (
          SELECT 1 FROM inventory_movements movement
          WHERE movement.movement_type = 'PRODUCT_RECEIPT'
            AND movement.reference_type = 'STOCK_RECEIPT'
            AND movement.reference_id = receipt.id
            AND movement.item_type = 'PRODUCT'
            AND movement.item_id = item.product_id
            AND movement.location = 'SELLABLE'
      )
), updated_products AS (
    UPDATE products product
    SET quantity_remaining = product.quantity_remaining + receipt_items.quantity,
        updated_at = now()
    FROM receipt_items
    WHERE product.product_id = receipt_items.product_id
    RETURNING product.product_id, receipt_items.receipt_id, receipt_items.quantity, product.quantity_remaining
)
INSERT INTO inventory_movements(
    item_type, item_id, location, scope_id, quantity_delta, quantity_after,
    movement_type, reference_type, reference_id, actor_id, actor_name, actor_role, created_at
)
SELECT 'PRODUCT', updated.product_id, 'SELLABLE', NULL, updated.quantity,
       updated.quantity_remaining, 'PRODUCT_RECEIPT', 'STOCK_RECEIPT', updated.receipt_id,
       manager.customer_id, manager.full_name, manager.role, receipt.received_at
FROM updated_products updated
JOIN stock_receipts receipt ON receipt.id = updated.receipt_id
CROSS JOIN customers manager
WHERE manager.email = 'manager.warehouse@shop.com'
ON CONFLICT DO NOTHING;

-- Raw-material receipt and opening supply for warehouse production tasks.
INSERT INTO raw_materials(code, name, unit, available_quantity, active)
SELECT material.code, material.name, material.unit, 0, TRUE
FROM (VALUES
    ('VAI-COTTON', 'Vải cotton pique', 'm'),
    ('VAI-DENIM', 'Vải denim', 'm'),
    ('NUT-CO', 'Nút áo 4 lỗ', 'cái')
) AS material(code, name, unit)
WHERE NOT EXISTS (SELECT 1 FROM raw_materials existing WHERE upper(existing.code) = upper(material.code));

INSERT INTO raw_material_receipts(receipt_code, supplier_id, supplier_code, supplier_name, received_at, status, total_cost, note, created_by)
SELECT 'NVL-DEMO-001', supplier.id, supplier.code, supplier.name, now(), 'POSTED', 9500000,
       'Phiếu nhập nguyên liệu mẫu để kiểm thử.', manager.customer_id
FROM suppliers supplier
CROSS JOIN customers manager
WHERE supplier.code = 'NCC-COTTON-TL'
  AND manager.email = 'manager.warehouse@shop.com'
  AND NOT EXISTS (SELECT 1 FROM raw_material_receipts existing WHERE existing.receipt_code = 'NVL-DEMO-001');

INSERT INTO raw_material_receipt_items(receipt_id, material_id, material_code, material_name, unit, quantity, unit_cost, line_total)
SELECT receipt.id, material.id, material.code, material.name, material.unit,
       demo.quantity, demo.unit_cost, demo.line_total
FROM raw_material_receipts receipt
JOIN (VALUES
    ('VAI-COTTON', 100::numeric, 50000::numeric, 5000000::numeric),
    ('VAI-DENIM', 80::numeric, 50000::numeric, 4000000::numeric),
    ('NUT-CO', 500::numeric, 1000::numeric, 500000::numeric)
) AS demo(material_code, quantity, unit_cost, line_total) ON TRUE
JOIN raw_materials material ON upper(material.code) = upper(demo.material_code)
WHERE receipt.receipt_code = 'NVL-DEMO-001'
ON CONFLICT (receipt_id, material_id) DO NOTHING;

WITH receipt_items AS (
    SELECT receipt.id AS receipt_id, item.material_id, item.quantity
    FROM raw_material_receipts receipt
    JOIN raw_material_receipt_items item ON item.receipt_id = receipt.id
    WHERE receipt.receipt_code = 'NVL-DEMO-001'
      AND NOT EXISTS (
          SELECT 1 FROM inventory_movements movement
          WHERE movement.movement_type = 'RAW_MATERIAL_RECEIPT'
            AND movement.reference_type = 'RAW_MATERIAL_RECEIPT'
            AND movement.reference_id = receipt.id
            AND movement.item_type = 'MATERIAL'
            AND movement.item_id = item.material_id
            AND movement.location = 'RAW_MATERIAL_AVAILABLE'
      )
), updated_materials AS (
    UPDATE raw_materials material
    SET available_quantity = material.available_quantity + receipt_items.quantity,
        updated_at = now()
    FROM receipt_items
    WHERE material.id = receipt_items.material_id
    RETURNING material.id, receipt_items.receipt_id, receipt_items.quantity, material.available_quantity
)
INSERT INTO inventory_movements(
    item_type, item_id, location, scope_id, quantity_delta, quantity_after,
    movement_type, reference_type, reference_id, actor_id, actor_name, actor_role, created_at
)
SELECT 'MATERIAL', updated.id, 'RAW_MATERIAL_AVAILABLE', NULL, updated.quantity,
       updated.available_quantity, 'RAW_MATERIAL_RECEIPT', 'RAW_MATERIAL_RECEIPT', updated.receipt_id,
       manager.customer_id, manager.full_name, manager.role, receipt.received_at
FROM updated_materials updated
JOIN raw_material_receipts receipt ON receipt.id = updated.receipt_id
CROSS JOIN customers manager
WHERE manager.email = 'manager.warehouse@shop.com'
ON CONFLICT DO NOTHING;

-- A recipe, a planned production task and requests waiting for approval.
INSERT INTO product_recipes(product_id, version, active, created_by)
SELECT product.product_id, 1, TRUE, manager.customer_id
FROM products product
CROSS JOIN customers manager
WHERE product.name = 'Polo Pique Everyday'
  AND manager.email = 'manager.warehouse@shop.com'
  AND NOT EXISTS (
      SELECT 1 FROM product_recipes existing
      WHERE existing.product_id = product.product_id AND existing.version = 1
  );

INSERT INTO product_recipe_items(recipe_id, material_id, material_code, material_name, unit, quantity_per_product)
SELECT recipe.id, material.id, material.code, material.name, material.unit, demo.quantity_per_product
FROM product_recipes recipe
JOIN products product ON product.product_id = recipe.product_id AND product.name = 'Polo Pique Everyday'
JOIN (VALUES ('VAI-COTTON', 1.200::numeric), ('NUT-CO', 2.000::numeric)) AS demo(material_code, quantity_per_product) ON TRUE
JOIN raw_materials material ON upper(material.code) = upper(demo.material_code)
WHERE recipe.version = 1
ON CONFLICT (recipe_id, material_id) DO NOTHING;

INSERT INTO production_plans(plan_code, product_id, recipe_id, target_quantity, completed_quantity, assigned_employee_id, due_date, status, note, created_by)
SELECT 'PP-DEMO-001', product.product_id, recipe.id, 20, 0, employee.employee_id,
       current_date + 7, 'PLANNED', 'Kế hoạch may áo polo mẫu để kiểm thử.', manager.customer_id
FROM products product
JOIN product_recipes recipe ON recipe.product_id = product.product_id AND recipe.version = 1
JOIN customers employee_account ON employee_account.email = 'nvkho01@shop.com'
JOIN employee_profiles employee ON employee.employee_id = employee_account.customer_id
CROSS JOIN customers manager
WHERE product.name = 'Polo Pique Everyday'
  AND manager.email = 'manager.warehouse@shop.com'
  AND NOT EXISTS (SELECT 1 FROM production_plans existing WHERE existing.plan_code = 'PP-DEMO-001');

INSERT INTO production_plan_materials(plan_id, material_id, material_code, material_name, unit, quantity_per_product, required_quantity)
SELECT plan.id, recipe_item.material_id, recipe_item.material_code, recipe_item.material_name,
       recipe_item.unit, recipe_item.quantity_per_product,
       recipe_item.quantity_per_product * plan.target_quantity
FROM production_plans plan
JOIN product_recipe_items recipe_item ON recipe_item.recipe_id = plan.recipe_id
WHERE plan.plan_code = 'PP-DEMO-001'
ON CONFLICT (plan_id, material_id) DO NOTHING;

INSERT INTO material_issue_requests(request_code, plan_id, employee_id, status, employee_note)
SELECT 'MI-DEMO-001', plan.id, plan.assigned_employee_id, 'PENDING',
       'Đề nghị cấp nguyên liệu cho kế hoạch may áo polo mẫu.'
FROM production_plans plan
WHERE plan.plan_code = 'PP-DEMO-001'
  AND NOT EXISTS (SELECT 1 FROM material_issue_requests existing WHERE existing.request_code = 'MI-DEMO-001');

INSERT INTO material_issue_request_items(request_id, plan_material_id, quantity)
SELECT request.id, plan_material.id, plan_material.required_quantity
FROM material_issue_requests request
JOIN production_plans plan ON plan.id = request.plan_id
JOIN production_plan_materials plan_material ON plan_material.plan_id = plan.id
WHERE request.request_code = 'MI-DEMO-001'
ON CONFLICT (request_id, plan_material_id) DO NOTHING;

-- Finished stock enables the employee request to be reviewed in the Manager portal.
UPDATE warehouse_finished_stock stock
SET quantity = 12, updated_at = now()
FROM products product
WHERE product.product_id = stock.product_id
  AND product.name = 'Polo Pique Everyday'
  AND stock.quantity = 0
  AND NOT EXISTS (
      SELECT 1 FROM inventory_movements movement
      WHERE movement.item_type = 'PRODUCT'
        AND movement.item_id = stock.product_id
        AND movement.location = 'FINISHED_WAREHOUSE'
  );

INSERT INTO inventory_movements(
    item_type, item_id, location, scope_id, quantity_delta, quantity_after,
    movement_type, reference_type, reference_id, actor_id, actor_name, actor_role
)
SELECT 'PRODUCT', stock.product_id, 'FINISHED_WAREHOUSE', NULL, stock.quantity,
       stock.quantity, 'OPENING', 'SEED_FINISHED_STOCK', stock.product_id,
       NULL, 'System (demo finished-stock opening)', 'SYSTEM'
FROM warehouse_finished_stock stock
JOIN products product ON product.product_id = stock.product_id
WHERE product.name = 'Polo Pique Everyday'
  AND stock.quantity > 0
  AND NOT EXISTS (
      SELECT 1 FROM inventory_movements movement
      WHERE movement.item_type = 'PRODUCT'
        AND movement.item_id = stock.product_id
        AND movement.location = 'FINISHED_WAREHOUSE'
  )
ON CONFLICT DO NOTHING;

INSERT INTO finished_goods_issue_requests(request_code, employee_id, status, employee_note)
SELECT 'FG-DEMO-001', employee.employee_id, 'PENDING',
       'Đề nghị chuyển 5 áo polo thành phẩm sang tồn bán để kiểm thử.'
FROM customers employee_account
JOIN employee_profiles employee ON employee.employee_id = employee_account.customer_id
WHERE employee_account.email = 'nvkho02@shop.com'
  AND NOT EXISTS (
      SELECT 1 FROM finished_goods_issue_requests existing WHERE existing.request_code = 'FG-DEMO-001'
  );

INSERT INTO finished_goods_issue_request_items(request_id, product_id, product_name, quantity)
SELECT request.id, product.product_id, product.name, 5
FROM finished_goods_issue_requests request
CROSS JOIN products product
WHERE request.request_code = 'FG-DEMO-001'
  AND product.name = 'Polo Pique Everyday'
ON CONFLICT (request_id, product_id) DO NOTHING;

-- HR demo attendance, leave requests and a published previous-month payslip.
INSERT INTO employee_attendance(employee_id, attendance_date, attendance_status, day_fraction, paid_equivalent_days, note, recorded_by)
SELECT employee.employee_id, current_date - 1, demo.attendance_status, 1,
       CASE WHEN demo.attendance_status = 'UNPAID_LEAVE' THEN 0 ELSE 1 END,
       'Bản ghi chấm công mẫu.', hr.customer_id
FROM (VALUES
    ('employee.directory@shop.com', 'WORKED'),
    ('nvbh01@shop.com', 'WORKED'),
    ('nvbh02@shop.com', 'PAID_LEAVE'),
    ('nvbh03@shop.com', 'WORKED'),
    ('nvkho01@shop.com', 'WORKED'),
    ('nvkho02@shop.com', 'SICK_LEAVE'),
    ('nvkho03@shop.com', 'WORKED')
) AS demo(email, attendance_status)
JOIN customers account ON account.email = demo.email
JOIN employee_profiles employee ON employee.employee_id = account.customer_id
CROSS JOIN customers hr
WHERE hr.email = 'qlnhansu@shop.com'
ON CONFLICT (employee_id, attendance_date) DO NOTHING;

INSERT INTO employee_leave_requests(employee_id, request_type, start_date, end_date, employee_note, status)
SELECT employee.employee_id, 'ANNUAL', current_date + 3, current_date + 4,
       'Đơn xin nghỉ phép mẫu đang chờ HR duyệt.', 'PENDING'
FROM customers account
JOIN employee_profiles employee ON employee.employee_id = account.customer_id
WHERE account.email = 'nvbh02@shop.com'
  AND NOT EXISTS (
      SELECT 1 FROM employee_leave_requests existing
      WHERE existing.employee_id = employee.employee_id
        AND existing.employee_note = 'Đơn xin nghỉ phép mẫu đang chờ HR duyệt.'
  );

INSERT INTO employee_leave_requests(employee_id, request_type, start_date, end_date, employee_note, status, reviewed_by, reviewed_at, reviewer_note)
SELECT employee.employee_id, 'SICK', current_date - 14, current_date - 14,
       'Đơn nghỉ ốm mẫu đã được HR duyệt.', 'APPROVED', hr.customer_id, now(), 'Dữ liệu mẫu.'
FROM customers account
JOIN employee_profiles employee ON employee.employee_id = account.customer_id
CROSS JOIN customers hr
WHERE account.email = 'nvkho02@shop.com'
  AND hr.email = 'qlnhansu@shop.com'
  AND NOT EXISTS (
      SELECT 1 FROM employee_leave_requests existing
      WHERE existing.employee_id = employee.employee_id
        AND existing.employee_note = 'Đơn nghỉ ốm mẫu đã được HR duyệt.'
  );

WITH previous_period AS (
    SELECT (date_trunc('month', current_date) - interval '1 month')::date AS period_start
)
INSERT INTO employee_payroll_periods(
    period_year, period_month, standard_paid_workdays, status,
    created_by, reviewed_by, published_by, reviewed_at, published_at
)
SELECT extract(year FROM period_start)::integer, extract(month FROM period_start)::integer,
       22, 'PUBLISHED', hr.customer_id, hr.customer_id, hr.customer_id, now(), now()
FROM previous_period
CROSS JOIN customers hr
WHERE hr.email = 'qlnhansu@shop.com'
  AND NOT EXISTS (
      SELECT 1 FROM employee_payroll_periods existing
      WHERE existing.period_year = extract(year FROM period_start)::integer
        AND existing.period_month = extract(month FROM period_start)::integer
  );

WITH previous_period AS (
    SELECT (date_trunc('month', current_date) - interval '1 month')::date AS period_start
)
INSERT INTO employee_payslips(
    payroll_period_id, employee_id, revision, status, contracted_monthly_salary,
    insurance_salary_base, paid_equivalent_days, gross_earnings, separate_benefits,
    employee_deductions, employer_contributions, take_home_pay, source_snapshot, published_at
)
SELECT period.id, employee.employee_id, 1, 'PUBLISHED', employee.monthly_base_salary,
       employee.insurance_salary_base, 22, employee.monthly_base_salary, 0,
       0, 0, employee.monthly_base_salary,
       jsonb_build_object('demo', TRUE, 'note', 'Seed demo; payroll rates are not inferred.'), now()
FROM employee_payroll_periods period
CROSS JOIN previous_period
JOIN employee_profiles employee ON TRUE
JOIN customers account ON account.customer_id = employee.employee_id AND account.role = 'EMPLOYEE'
WHERE period.period_year = extract(year FROM previous_period.period_start)::integer
  AND period.period_month = extract(month FROM previous_period.period_start)::integer
  AND account.email IN (
      'employee.directory@shop.com', 'nvbh01@shop.com', 'nvbh02@shop.com', 'nvbh03@shop.com',
      'nvkho01@shop.com', 'nvkho02@shop.com', 'nvkho03@shop.com'
  )
  AND NOT EXISTS (
      SELECT 1 FROM employee_payslips existing
      WHERE existing.employee_id = employee.employee_id
        AND existing.payroll_period_id = period.id
        AND existing.revision = 1
  );

INSERT INTO employee_payroll_lines(payslip_id, line_type, code, description, quantity, rate, amount, display_order)
SELECT payslip.id, 'EARNING', 'BASE_SALARY', 'Lương cơ bản tháng (demo)', 22,
       payslip.gross_earnings / 22, payslip.gross_earnings, 1
FROM employee_payslips payslip
JOIN employee_payroll_periods period ON period.id = payslip.payroll_period_id
WHERE payslip.status = 'PUBLISHED'
  AND payslip.revision = 1
  AND period.period_year = extract(year FROM date_trunc('month', current_date) - interval '1 month')::integer
  AND period.period_month = extract(month FROM date_trunc('month', current_date) - interval '1 month')::integer
  AND NOT EXISTS (
      SELECT 1 FROM employee_payroll_lines existing
      WHERE existing.payslip_id = payslip.id AND existing.code = 'BASE_SALARY'
  );



COMMIT;

-- Catalog ICONDENIM, chi them san pham chua co theo ten.
BEGIN;
INSERT INTO categories(name)
SELECT 'Set đồ'
WHERE NOT EXISTS (SELECT 1 FROM categories category WHERE lower(category.name) = lower('Set đồ'));

WITH seed(category_name, name, colors, sizes, price, sale_price, stock, image_url, color_images) AS (
    VALUES
        ('Áo polo', 'Áo Polo Nam Tay Dài Dệt Kim Arthur Form Regular', 'Đen,Nâu', 'S,M,L,XL,XXL', 649000::numeric, 584100::numeric, 12, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tay-dai-det-kim-arthur-form-regular_4332_c296db31f70b4f6589a59a86647a27c0_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tay-dai-det-kim-arthur-form-regular_4332_c296db31f70b4f6589a59a86647a27c0_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tay-dai-det-kim-arthur-form-regular_4324_f7898c5397664c0f8bb30a8f9b2ca845_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Tay Dài Dệt Kim Erge Form Regular', 'Đen,Trắng,Xám Melange', 'S,M,L,XL,XXL', 549000::numeric, 494100::numeric, 50, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tay-dai-det-kim-erge-form-regular__4__b6bf38de24384d4aa2c1c05c281708b9_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tay-dai-det-kim-erge-form-regular__4__b6bf38de24384d4aa2c1c05c281708b9_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tay-dai-det-kim-erge-form-regular__5__3087d9c45e7a4af3a66dfbd9d20565ed_large.jpg"],"Xám Melange":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tay-dai-det-kim-erge-form-regular__6__4182b793ab2d42aca14c9033cbc5543e_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Vớ Nam Cố Ngắn Ankle Anchor', 'Trắng,Xám,Đen', 'Freesize', 49000::numeric, 44100::numeric, 13, 'https://cdn.hstatic.net/products/1000360022/vo-nam-co-thap-ankle-icondenim-anchor__3__10cae5d95dce485f94a90d1040a2f6e4_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/vo-nam-co-thap-ankle-icondenim-anchor__3__10cae5d95dce485f94a90d1040a2f6e4_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/vo-nam-co-thap-ankle-icondenim-anchor__5__84a25ec66544477d997c93a87878507a_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/vo-nam-co-thap-ankle-icondenim-anchor__4__c17d2036818544dd915f769569d0457b_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Vớ Nam Cổ Thấp Dynamic Stride Low-cut', 'Combo Xám Đen', 'Freesize', 69000::numeric, 62100::numeric, 29, 'https://cdn.hstatic.net/products/1000360022/vo-nam-co-thap-dynamic-stride-low-cut__2__7702f457937a4f0084f46f459093f76b_large.jpg', '{"Combo Xám Đen":["https://cdn.hstatic.net/products/1000360022/vo-nam-co-thap-dynamic-stride-low-cut__2__7702f457937a4f0084f46f459093f76b_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Matcha Club Form Regular', 'Be Nhạt', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 18, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-matcha-club-form-regular__3__ea428be459a64d29b5c65c3451576fe9_large.jpg', '{"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-matcha-club-form-regular__3__ea428be459a64d29b5c65c3451576fe9_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Brew Mates Form Boxy', 'Trắng Kem,Đen,Nâu', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-brew-mates-form-boxy__6__0c75f3b8cfde4bf9bef2dfc434cc4830_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-brew-mates-form-boxy__6__0c75f3b8cfde4bf9bef2dfc434cc4830_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-brew-mates-form-boxy__4__2577baee3f6047959475b18ec7b0df92_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-brew-mates-form-boxy__5__11b8b03f14d34cb8beef6546910d4d95_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Ledger Form Regular', 'Trắng,Đen,Xanh Nhạt,Xanh Đen', 'S,M,L,XL,XXL', 369000::numeric, 332100::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-ledger-form-regular_4285_6c8d6e20bb4b465abed2da1172b0fe07_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-ledger-form-regular_4285_6c8d6e20bb4b465abed2da1172b0fe07_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-ledger-form-regular_4270_9efd8627dad34ac88ed4b9624dca7f15_large.jpg"],"Xanh Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-ledger-form-regular_4273_236c582210de43c1bc4e060d67aafccd_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-ledger-form-regular_4269_b872d4dc6aef4bb681a1f63d7ba261c9_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Nỉ Nam Belvar Form Regular', 'Xanh Đen', 'S,M,L,XL,XXL', 699000::numeric, 629100::numeric, 49, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-ni-nam-belvar-form-regular__2__3792a0d7d5a343ac9c472c555bb8851c_large.jpg', '{"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-ni-nam-belvar-form-regular__2__3792a0d7d5a343ac9c472c555bb8851c_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Contrast Form Regular', 'Trắng Kem', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 33, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-contrast-form-regular__3__8b0ea1d0e75544c6890e10a9831fe854_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-contrast-form-regular__3__8b0ea1d0e75544c6890e10a9831fe854_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Nỉ Cardigan Nam Corwin Form Regular', 'Đỏ Đô', 'S,M,L,XL,XXL', 479000::numeric, 431100::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-ni-cardigan-nam-corwin-form-regular__3__94c23cb62d36420d92f9338fb20c9941_large.jpg', '{"Đỏ Đô":["https://cdn.hstatic.net/products/1000360022/ao-khoac-ni-cardigan-nam-corwin-form-regular__3__94c23cb62d36420d92f9338fb20c9941_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Flannel Gridline Form Loose', 'Caro Nâu,Caro Xanh Đậm', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-flannel-gridline-form-loose_6813_105a94face0f4c6e997d8ed7ef2e4167_large.jpg', '{"Caro Nâu":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-flannel-gridline-form-loose_6813_105a94face0f4c6e997d8ed7ef2e4167_large.jpg"],"Caro Xanh Đậm":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-flannel-gridline-form-loose_6804_b6325040d71d427a986167eba4522dec_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Modern Culture Form Boxy', 'Sọc Xanh', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/_o_s__mi_nam_tay_ng_n_modern_culture_form_boxy__2__b68e9f5701d3401e9a44b55a944fc799_large.jpg', '{"Sọc Xanh":["https://cdn.hstatic.net/products/1000360022/_o_s__mi_nam_tay_ng_n_modern_culture_form_boxy__2__b68e9f5701d3401e9a44b55a944fc799_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Cargo Nam Ridge Form Loose', 'Xám Wash', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 10, 'https://cdn.hstatic.net/products/1000360022/quan-short-cargo-nam-ridge-form-loose__3__d3beb9ce0a11466289fe0f9e6725e75a_large.jpg', '{"Xám Wash":["https://cdn.hstatic.net/products/1000360022/quan-short-cargo-nam-ridge-form-loose__3__d3beb9ce0a11466289fe0f9e6725e75a_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Sweatshirt Nam Camber Form Regular', 'Đỏ Đô', 'S,M,L,XL,XXL', 499000::numeric, 449100::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-nam-camber-form-regular__3__143889da1f164509b9ced364c7480fe0_large.jpg', '{"Đỏ Đô":["https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-nam-camber-form-regular__3__143889da1f164509b9ced364c7480fe0_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jogger Nam Norvik Form Regular', 'Be,Đen', '29,30,31,32,33,34,36', 479000::numeric, 431100::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-norvik-form-regular__4__213a4b741b184d0d999f6e454c171a5f_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-norvik-form-regular__4__213a4b741b184d0d999f6e454c171a5f_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-norvik-form-regular__6__38d392dc262043b3bdc2966acdcb491f_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Unfinished Form Regular', 'Trắng,Đen,Xanh,Xám', 'S,M,L,XL,XXL', 299000::numeric, 269100::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-unfinished-form-regular__8__6092857a70c14ed3a23b3502713f74af_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-unfinished-form-regular__8__6092857a70c14ed3a23b3502713f74af_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-unfinished-form-regular__4__8473c6c470d2418ea3d7bc570eeb2347_large.jpg"],"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-unfinished-form-regular__5__d78841f0199e4ee8ba06bf25c91fa469_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-unfinished-form-regular__7__18421c4d2d9f4ea9bad57f2a47a3f744_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Sutton Form Regular', 'Be', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-sutton-form-regular__3__b446616617644eafa9a564a8f9a40601_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-sutton-form-regular__3__b446616617644eafa9a564a8f9a40601_large.jpg"]}'::jsonb),
        ('Set đồ', 'Set Đồ Nam Fearless Form Regular', 'Áo Khoác Xanh,Quần Short Xanh', 'S,M,L,XL,XXL', 341100::numeric, NULL::numeric, 33, 'https://cdn.hstatic.net/products/1000360022/set-do-nam-fearless-form-regular__4__13a05936d57a4697845b08ef7fadaffe_large.jpg', '{"Áo Khoác Xanh":["https://cdn.hstatic.net/products/1000360022/set-do-nam-fearless-form-regular__4__13a05936d57a4697845b08ef7fadaffe_large.jpg"],"Quần Short Xanh":["https://cdn.hstatic.net/products/1000360022/set-do-nam-fearless-form-regular__11__27b1df576e724eb1abc2629a9650e624_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Good Times Form Regular', 'Đen', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 45, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-good-times-form-regular__4__71a239ab77264b6d9842791f67cbcdbb_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-good-times-form-regular__4__71a239ab77264b6d9842791f67cbcdbb_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Arabica Club Form Regular', 'Be', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-arabica-club-form-regular__3__3f25151d29694532930c74ac93ffccbf_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-arabica-club-form-regular__3__3f25151d29694532930c74ac93ffccbf_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Thắt Lưng Nam Da Vertex', 'Đen', 'Freesize', 499000::numeric, 449100::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/that-lung-nam-da-vertex__5__e170ebd8a2a640aeac9a264b4de67801_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/that-lung-nam-da-vertex__5__e170ebd8a2a640aeac9a264b4de67801_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Thắt Lưng Nam Da Command', 'Đen,Xanh Đen', 'Freesize', 499000::numeric, 449100::numeric, 28, 'https://cdn.hstatic.net/products/1000360022/that-lung-nam-da-command__1__c730c3d95589491b8c19671464acc246_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/that-lung-nam-da-command__1__c730c3d95589491b8c19671464acc246_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/that-lung-nam-da-command__2__d0d112a1c86f49f29b1070b5b470812a_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Thắt Lưng Nam Da Forge', 'Đen,Đen Nâu', 'Freesize', 499000::numeric, 449100::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/that-lung-nam-da-forge__1__daf483a088e548229df7e9409d57065f_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/that-lung-nam-da-forge__1__daf483a088e548229df7e9409d57065f_large.jpg"],"Đen Nâu":["https://cdn.hstatic.net/products/1000360022/that-lung-nam-da-forge__2__42ea0d52d84645f3adab3bddfd5ebb82_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Len Nam Milano Knit Form Regular', 'Đen,Nâu', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-thun-len-nam-milano-knit-form-regular__5__b1ee9d97108547debdd03e5ea5c09d9f_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-len-nam-milano-knit-form-regular__5__b1ee9d97108547debdd03e5ea5c09d9f_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-thun-len-nam-milano-knit-form-regular__3__781577967a2d468e9bb6b7b82ca14c7d_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Knit Nam Veyron Form Regular', 'Đen,Be', 'S,M,L,XL,XXL', 699000::numeric, 629100::numeric, 41, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-knit-nam-veyron-form-regular__5__0998ecea363545e5bfa6b09ef3f5fd77_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-knit-nam-veyron-form-regular__5__0998ecea363545e5bfa6b09ef3f5fd77_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-khoac-knit-nam-veyron-form-regular__3__63a76f986ea743d6838ede2c979c8c8b_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Len Nam Tay Dài Method Form Regular', 'Đen,Trắng', 'S,M,L,XL,XXL', 499000::numeric, 449100::numeric, 18, 'https://cdn.hstatic.net/products/1000360022/ao-thun-len-nam-tay-dai-method-form-regular__4__7f6ac5d3286140cb80e62f176c01170d_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-len-nam-tay-dai-method-form-regular__4__7f6ac5d3286140cb80e62f176c01170d_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-len-nam-tay-dai-method-form-regular__5__728a1bc0e43d44c69141bb2668acf733_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Len Nam Thread Form Regular', 'Đen,Trắng,Be', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 25, 'https://cdn.hstatic.net/products/1000360022/ao-len-nam-thread-form-regular__5__90828c8da99c42569c351afe12e61fad_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-len-nam-thread-form-regular__5__90828c8da99c42569c351afe12e61fad_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-len-nam-thread-form-regular__8__1477ecb9f83c471db0a484de1f669ad1_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-len-nam-thread-form-regular__6__99dce5c4cb1041aa927aaf0b19509718_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Len Nam Poise Form Regular', 'Trắng Kem,Đen,Xám Melange', 'S,M,L,XL,XXL', 499000::numeric, 449100::numeric, 19, 'https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-poise-form-regular__3__8d049c78af3a447394a5be369dc95179_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-poise-form-regular__3__8d049c78af3a447394a5be369dc95179_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-poise-form-regular__4__5067bdaf8e174857ae94a9dcc61452c7_large.jpg"],"Xám Melange":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-poise-form-regular__5__269d6b20666f40e3a041c74c202f2401_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Len Nam Solace Form Regular', 'Đen,Xám', 'S,M,L,XL,XXL', 529000::numeric, 476100::numeric, 13, 'https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-solace-form-regular__4__09fb066587d24458b1825531325dde33_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-solace-form-regular__4__09fb066587d24458b1825531325dde33_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-solace-form-regular__5__62b9eaf363fc4843998ef4eed6c50e4d_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Len Nam Anchor Form Cuffed Beanie', 'Đen,Xám Melange', 'Freesize', 299000::numeric, 269100::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/non-len-nam-anchor-form-cuffed-beanie__5__31ac756526ea4353812f7a60ac8fbec9_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/non-len-nam-anchor-form-cuffed-beanie__5__31ac756526ea4353812f7a60ac8fbec9_large.jpg"],"Xám Melange":["https://cdn.hstatic.net/products/1000360022/non-len-nam-anchor-form-cuffed-beanie__4__8171d1e8d2d94020a78c492fcedf64b6_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Len Nam Belcourt Form Regular', 'Trắng,Be', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 12, 'https://cdn.hstatic.net/products/1000360022/ao-len-nam-belcourt-form-regular__3__4bf170a577154f7aadd4fb91a69a8828_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-len-nam-belcourt-form-regular__3__4bf170a577154f7aadd4fb91a69a8828_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-len-nam-belcourt-form-regular__4__8d20600421b54a94ad02259f054ef68f_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Gió Nam Wind Guard Form Regular', 'Đen,Nâu,Rêu', 'S,M,L,XL,XXL', 529000::numeric, 476100::numeric, 34, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-gio-nam-wind-guard-form-regular__5__b08cf339f7dd4ec29e16802ecf6926db_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-gio-nam-wind-guard-form-regular__5__b08cf339f7dd4ec29e16802ecf6926db_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-khoac-gio-nam-wind-guard-form-regular__3__ca3bb5479af34b4d87b21bb2ece1de04_large.jpg"],"Rêu":["https://cdn.hstatic.net/products/1000360022/ao-khoac-gio-nam-wind-guard-form-regular__6__97171ef15d96434488a7cc840193961d_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Bramor Form Regular', 'Trắng Phối Xanh', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-bramor-form-regular__3__bf33d10e7bc5445ab96d60d8abfdbdce_large.jpg', '{"Trắng Phối Xanh":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-bramor-form-regular__3__bf33d10e7bc5445ab96d60d8abfdbdce_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Composed Form Slim Straight', 'Be,Be Xám,Đen', '29,30,31,32,33,34,36', 479000::numeric, 431100::numeric, 42, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-composed-form-slim-straight__4__dc5f6d7bde4d482e82454260b028105c_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-composed-form-slim-straight__4__dc5f6d7bde4d482e82454260b028105c_large.jpg"],"Be Xám":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-composed-form-slim-straight__3__260a71e10597442282d87a500923403a_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-composed-form-slim-straight__2__d49aaceb506d41eca2c55a3b75516ab7_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam No Cap Form Boxy', 'Be,Đen', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 24, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-no-cap-form-boxy89_6124409b0bb742c4a1049e07a0976a47_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-no-cap-form-boxy89_6124409b0bb742c4a1049e07a0976a47_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/883a0786_14299cfab68046c5afa03ed7f6cfb64e_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Expedition Form Regular', 'Trắng Kem', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 29, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-expedition-form-regular__3__08aedbeeb2b944c19615a4da339fe7b8_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-expedition-form-regular__3__08aedbeeb2b944c19615a4da339fe7b8_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Game Day Form Regular', 'Xám', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 42, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-game-day-form-regular__3__8951f3c93c064d6e8823c016a03c165a_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-game-day-form-regular__3__8951f3c93c064d6e8823c016a03c165a_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Athletic Club Form Regular', 'Be Nhạt,Xám', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-athletic-club-form-regular__4__085ea5dd3b974e5abb598fec98bbae65_large.jpg', '{"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-athletic-club-form-regular__4__085ea5dd3b974e5abb598fec98bbae65_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-athletic-club-form-regular__3__c00c470756b1424dad2557c587e6a183_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Vớ Nam Cổ Cao Rally Form Crew', 'Trắng Kem,Xanh Đen', 'Freesize', 49000::numeric, 44100::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/vo-nam-co-cao-rally-form-crew__3__cd91ba17e56744d3a5f9b4d7dd64e779_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/vo-nam-co-cao-rally-form-crew__3__cd91ba17e56744d3a5f9b4d7dd64e779_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/vo-nam-co-cao-rally-form-crew__4__26fc2fb9cf824a3b8ba73848fcd456fe_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Sterling Form Regular', 'Xanh,Đen,Trắng', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 14, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-sterling-form-regular__4__ceeb1ef6f1a9415fab24fc23887f0dc5_large.jpg', '{"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-sterling-form-regular__4__ceeb1ef6f1a9415fab24fc23887f0dc5_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-sterling-form-regular__3__f606c1c3e01d4954a0396d0ec987a329_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-sterling-form-regular__6__2f4bf92cdfea4264a81c8bb028cf1b96_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Garfield Preppy Paws Check Form Relaxed', 'Caro Đen Trắng', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-garfield-preppy-paws-check-form-relaxed__3__385ff0725e644f46a5b087692d74140f_large.jpg', '{"Caro Đen Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-garfield-preppy-paws-check-form-relaxed__3__385ff0725e644f46a5b087692d74140f_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Garfield Dream Team Form Relaxed', 'Trắng Sọc Đen', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 20, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-garfield-dream-team-form-relaxed__3__8af9a89300a64acfb4146c642abb16c4_large.jpg', '{"Trắng Sọc Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-garfield-dream-team-form-relaxed__3__8af9a89300a64acfb4146c642abb16c4_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Terrain Form Loose', 'Xám Wash', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 45, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-terrain-form-loose__2__bf7ed3e2addc440e9566f48793bf2d0b_large.jpg', '{"Xám Wash":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-terrain-form-loose__2__bf7ed3e2addc440e9566f48793bf2d0b_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Classic Bear Stripe Form Regular', 'Sọc Xanh Be', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-classic-bear-stripe-form-regular__3__3a130898d8ae426ebf768b398f179f38_large.jpg', '{"Sọc Xanh Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-classic-bear-stripe-form-regular__3__3a130898d8ae426ebf768b398f179f38_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Broomley Form Loose', 'Trắng Kem,Xanh Đen', '29,30,31,32,33,34,36', 379000::numeric, 341100::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-broomley-form-loose__2__67089d1f64964ec59eb33b5dfcebf45b_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-broomley-form-loose__2__67089d1f64964ec59eb33b5dfcebf45b_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-broomley-form-loose__4__30b8567b6e1c40f59dce02e5f505d6f6_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Keaton Form Boxy', 'Kem,Xanh Đen', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-keaton-form-boxy__5__ce6525d06a1b4d99b80be827503af3e1_large.jpg', '{"Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-keaton-form-boxy__5__ce6525d06a1b4d99b80be827503af3e1_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-keaton-form-boxy__4__e7ad4da8d34144f296c54e1e85879dae_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Khăn Bandana Pennant', 'Xanh Đen', 'Freesize', 119000::numeric, 107100::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/khan-bandana-pennant__2__752d814d93474728a64f352db9cf3a24_large.jpg', '{"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/khan-bandana-pennant__2__752d814d93474728a64f352db9cf3a24_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Ví Da Nam Emblem Form Bifold', 'Đen,Rêu', 'Freesize', 379000::numeric, 341100::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/0m1a0013_fd569a534b7943f294490871e6da748e_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/0m1a0013_fd569a534b7943f294490871e6da748e_large.jpg"],"Rêu":["https://cdn.hstatic.net/products/1000360022/vi-da-nam-emblem-form-bifold__4__1596662ca2ea43fe9cee9b891fcf70bc_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Ví Da Nam Matrix Wallet Form Bifold', 'Đen', 'Freesize', 379000::numeric, 341100::numeric, 20, 'https://cdn.hstatic.net/products/1000360022/vi-da-nam-matrix-wallet-form-bifold__2__4830aa5006634006804e2f08ca48bd5c_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/vi-da-nam-matrix-wallet-form-bifold__2__4830aa5006634006804e2f08ca48bd5c_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Garfield Retro Mascot Form Boxy', 'Be Sọc Xanh Đen', 'S,M,L,XL,XXL', 431100::numeric, NULL::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-garfield-retro-mascot-form-boxy__2__b45d07d4b59f4b86a6ad507d263849b4_large.jpg', '{"Be Sọc Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-garfield-retro-mascot-form-boxy__2__b45d07d4b59f4b86a6ad507d263849b4_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Garfield Comic Mood Form Regular', 'Đen Wash', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-garfield-comic-mood-form-regular__2__da428c655b6b4dc2b4c2b6b3247a2f93_large.jpg', '{"Đen Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-garfield-comic-mood-form-regular__2__da428c655b6b4dc2b4c2b6b3247a2f93_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Garfield Faded Vintage Form Boxy', 'Xám Wash', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 29, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-garfield-faded-vintage-form-boxy__2__027cedcaf5184f46b8c8c60e001c487f_large.jpg', '{"Xám Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-garfield-faded-vintage-form-boxy__2__027cedcaf5184f46b8c8c60e001c487f_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Nam Granite Form Regular', 'Đen', 'S,M,L,XL,XXL', 749000::numeric, 674100::numeric, 30, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-nam-granite-form-regular__3__a224e127ba4341f08c101317fb8ee309_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-nam-granite-form-regular__3__a224e127ba4341f08c101317fb8ee309_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Mắt Kính Nam Gọng Vuông Royal Frame', 'Nâu Nhạt,Đen', 'Freesize', 299000::numeric, 269100::numeric, 19, 'https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-vuong-royal-frame73_8bb25492e20b424dbb609eaadcb7d6e2_large.jpg', '{"Nâu Nhạt":["https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-vuong-royal-frame73_8bb25492e20b424dbb609eaadcb7d6e2_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-vuong-royal-frame71_7118f93fde9f4b67871d5c5bb6328c2c_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Mắt Kính Nam Gọng Vuông Elite Shade', 'Nâu,Rêu', 'Freesize', 299000::numeric, 269100::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-vuong-elite-shade__3__b41a40c055f54fb68b118cf6da88e379_large.jpg', '{"Nâu":["https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-vuong-elite-shade__3__b41a40c055f54fb68b118cf6da88e379_large.jpg"],"Rêu":["https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-vuong-elite-shade__4__7a48618eeb5840658e2261d1487ccb8b_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Mắt Kính Nam Gọng Chữ Nhật Midnight', 'Đen,Xám Tím,Xanh Blue', 'Freesize', 299000::numeric, 269100::numeric, 38, 'https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-chu-nhat-midnight11_7e782de4c1ac41a7bee3ee7d0f468f44_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-chu-nhat-midnight11_7e782de4c1ac41a7bee3ee7d0f468f44_large.jpg"],"Xám Tím":["https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-chu-nhat-midnight09_2faeb1f5bc604eb6a1b9870eea958c83_large.jpg"],"Xanh Blue":["https://cdn.hstatic.net/products/1000360022/mat-kinh-nam-gong-chu-nhat-midnight10_53183bfac5b04e4797ab221017199fb2_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Lưỡi Trai Nam Athletic', 'Xanh Denim', 'Freesize', 279000::numeric, 251100::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-athletic__2__8e7c55d13a6a4639b86e4a569143f8f6_large.jpg', '{"Xanh Denim":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-athletic__2__8e7c55d13a6a4639b86e4a569143f8f6_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Lưỡi Trai Nam Headfield', 'Trắng Kem,Xanh Đen', 'Freesize', 279000::numeric, 251100::numeric, 15, 'https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-headfield__3__5da7e87876b347158af3283dfd374ac3_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-headfield__3__5da7e87876b347158af3283dfd374ac3_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-headfield__5__c617db581e1542ffafea49c20e9dce41_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Lưỡi Trai Nam Archive Mode', 'Sọc Xám Trắng', 'Freesize', 279000::numeric, 251100::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-archive-mode__3__e6aa128f4b7e4461b58342582190a8da_large.jpg', '{"Sọc Xám Trắng":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-archive-mode__3__e6aa128f4b7e4461b58342582190a8da_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Phao Nam Waypoint Form Regular', 'Be Nhạt,Đen,Be Đậm', 'S,M,L,XL,XXL', 799000::numeric, 719100::numeric, 18, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-waypoint-form-regular__5__bed84fd58f6c4b1db2b4e48cc91e701f_large.jpg', '{"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-waypoint-form-regular__5__bed84fd58f6c4b1db2b4e48cc91e701f_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-waypoint-form-regular__3__7f6e14a8574c4be1a7b06baf15cbfd8a_large.jpg"],"Be Đậm":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-waypoint-form-regular__4__6ba14805b4e44d8eafad3a8ccf4e5bde_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Nam Da Lộn Fireside Form Regular', 'Xám', 'S,M,L,XL,XXL', 629000::numeric, 566100::numeric, 50, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-nam-da-lon-fireside-form-regular__3__be588980b47944d793765bc065ba4f1f_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/ao-khoac-nam-da-lon-fireside-form-regular__3__be588980b47944d793765bc065ba4f1f_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Da Lộn Nam Health Form Regular', 'Đen,Kem', 'S,M,L,XL,XXL', 629000::numeric, 566100::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-da-lon-nam-health-form-regular__5__13eb9134a04447eeb6adc052b7691ef9_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-da-lon-nam-health-form-regular__5__13eb9134a04447eeb6adc052b7691ef9_large.jpg"],"Kem":["https://cdn.hstatic.net/products/1000360022/ao-khoac-da-lon-nam-health-form-regular__3__977e68978369416dbd856101cc09ab3a_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Phao Nam Frost Shield Form Regular', 'Kem,Đen,Nâu', 'S,M,L,XL,XXL', 899000::numeric, 809100::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-frost-shield-form-regular__4__53ddd78a0bcc44b681c5cfa685dc1087_large.jpg', '{"Kem":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-frost-shield-form-regular__4__53ddd78a0bcc44b681c5cfa685dc1087_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao_khoac_phao_den_tren_nen_xam_199c76feb90948fdbf6799360d44d917_large.png"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-frost-shield-form-regular__6__defc6286a9284b7d8226d7d324684a8d_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Granite Form Slim', 'Xám,Be,Xanh Đen,Nâu', '29,30,31,32,33,34,36', 479000::numeric, 431100::numeric, 22, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-granite-form-slim__7__adc379567e05406784b209d9e9e4093d_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-granite-form-slim__7__adc379567e05406784b209d9e9e4093d_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-granite-form-slim__9__25c089e4819c401ab4d86d6072418c92_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-granite-form-slim__8__8e09aefca94c48a39994bd8b61f786b4_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-granite-form-slim__6__73e0c8646c2f4b1fad0f1cdf4f7c35e3_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam ICON AM Parallel Form Boxy', 'Kem Sọc Đen,Xanh Sọc Kem', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-icon-am-parallel-form-boxy__3__465ebf67f20a490bb239cc71379359ee_large.jpg', '{"Kem Sọc Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-icon-am-parallel-form-boxy__3__465ebf67f20a490bb239cc71379359ee_large.jpg"],"Xanh Sọc Kem":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-icon-am-parallel-form-boxy__5__b1914dde2a6d450589321cb0b0eae97d_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Ví Da Nam Urban Stitch Bifold', 'Đen,Xám', 'Freesize', 449000::numeric, 404100::numeric, 11, 'https://cdn.hstatic.net/products/1000360022/vi-da-nam-urban-stitch-bifold__4__cf8a6621dff441bcb3fb8fc13d15a953_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/vi-da-nam-urban-stitch-bifold__4__cf8a6621dff441bcb3fb8fc13d15a953_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/vi-da-nam-urban-stitch-bifold__3__64926ecb90174bdfbc8db495b3567f86_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Vớ Nam Modal Ease Form Crew Premium', 'Xanh Đen,Trắng,Đen', 'Freesize', 59000::numeric, 53100::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/vo-nam-modal-ease-form-crew-premium__4__b7687cd9c945412e8843ca163178ebf9_large.jpg', '{"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/vo-nam-modal-ease-form-crew-premium__4__b7687cd9c945412e8843ca163178ebf9_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/vo-nam-modal-ease-form-crew-premium__2__56b622aa23e943cb9e00ea7a5d3288b9_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/vo-nam-modal-ease-form-crew-premium__3__53c058d667944bde945fae751d9f71a8_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Marks Form Regular', 'Trắng,Đen,Be,Nâu,Xanh Đen', 'S,M,L,XL,XXL', 299000::numeric, 269100::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marks-form-regular__13__6a3bed328fae42f0a1d90cac3ce54ef7_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marks-form-regular__13__6a3bed328fae42f0a1d90cac3ce54ef7_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marks-form-regular__14__29953171033140babfe8a095ec5f44d2_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marks-form-regular__16__ef2d5ad0154245199c5f6633a086e589_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marks-form-regular__12__c1e7f56ffbe04f288b08e5d28fb04da7_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marks-form-regular__15__bad41cb43f5c4de0a8b5346c2288a824_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Len Nam Urban Stripe Form Regular', 'Sọc Be,Sọc Đen', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 24, 'https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-urban-stripe-form-regular__3__2bdd6c0467884637beab8058673772a4_large.jpg', '{"Sọc Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-urban-stripe-form-regular__3__2bdd6c0467884637beab8058673772a4_large.jpg"],"Sọc Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-urban-stripe-form-regular__2__f1704792a6824ca9a402f537f3c6379c_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Len Nam Leisure Form Regular', 'Sọc Xanh Kem', 'S,M,L,XL,XXL', 499000::numeric, 449100::numeric, 34, 'https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-leisure-form-regular__1__c26bfe9f8bae4a52855f635a240ccdef_large.jpg', '{"Sọc Xanh Kem":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-leisure-form-regular__1__c26bfe9f8bae4a52855f635a240ccdef_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Urban Stitch Form Relaxed', 'Xanh Indigo', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 31, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-namtay-dai-urban-stitch-form-relaxed__3__97027607e83b467e837573a1883799e3_large.jpg', '{"Xanh Indigo":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-namtay-dai-urban-stitch-form-relaxed__3__97027607e83b467e837573a1883799e3_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Gió Nam Wild Track Form Loose', 'Trắng Kem', 'S,M,L,XL,XXL', 599000::numeric, 539100::numeric, 45, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-gio-nam-wild-track-form-loose__2__8695e13c7c2544a186d8788da25192c3_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-khoac-gio-nam-wild-track-form-loose__2__8695e13c7c2544a186d8788da25192c3_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Simple Sports Form Boxy', 'Đen', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 24, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-simple-sports-form-boxy__2__6a638b34d142407899707313cf621fe1_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-simple-sports-form-boxy__2__6a638b34d142407899707313cf621fe1_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Emtry Form Boxy', 'Be,Đen', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 48, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-emtry-form-boxy__2__4a1064cb79894d7cbc9300e8d5417608_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-emtry-form-boxy__2__4a1064cb79894d7cbc9300e8d5417608_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-emtry-form-boxy__4__b9de6b7a2928468387a465dc88454cbb_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài ICON AM Readyday Form Regular', 'Xanh Indigo', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 38, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-icon-am-readyday-form-regular__1__600cb01d60d647039b289b1c2639ad37_large.jpg', '{"Xanh Indigo":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-icon-am-readyday-form-regular__1__600cb01d60d647039b289b1c2639ad37_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Garfield Club Form Regular', 'Be,Xanh', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-garfield-club-form-regular__3__4eed4c8be96f458cb7421ceb67bf4cbd_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-garfield-club-form-regular__3__4eed4c8be96f458cb7421ceb67bf4cbd_large.jpg"],"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-garfield-club-form-regular__5__5260c0f3676546f79a643585c44fd091_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Serene Form Trunks', 'Trắng,Xám,Đen', '29,30,31,32,33,34,36', 119000::numeric, 107100::numeric, 30, 'https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-serene-form-trunks__4__af51cbb8995a44038aca965f9b93bb53_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-serene-form-trunks__4__af51cbb8995a44038aca965f9b93bb53_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-serene-form-trunks__5__53b991598cf54cc5b4c9b14ce15015e1_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-serene-form-trunks__3__819fcaa2366045e3835280891f0a8c3b_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn ICON AM Workplay Form Relaxed', 'Kem,Xám Nhạt', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 36, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-icon-am-workplay-form-relaxed__2__150c4720cea848e3a04626329a3c1c68_large.jpg', '{"Kem":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-icon-am-workplay-form-relaxed__2__150c4720cea848e3a04626329a3c1c68_large.jpg"],"Xám Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-icon-am-workplay-form-relaxed__4__e05948c78b944560aa501606e5bfd196_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Ash Grey Form Straight', 'Xám Wash', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-ash-grey-form-straight__2__3f7e7eeddcca47ce82fc6492a377d8c1_large.jpg', '{"Xám Wash":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-ash-grey-form-straight__2__3f7e7eeddcca47ce82fc6492a377d8c1_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Faded Form Loose', 'Xám Wash', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 40, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-faded-form-loose__2__40e5afe528d64f1092c33fdd2ebb77bc_large.jpg', '{"Xám Wash":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-faded-form-loose__2__40e5afe528d64f1092c33fdd2ebb77bc_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Jean Nam Stoneveil Form Loose', 'Xám,Xanh Đen', '29,30,31,32,33,34,36', 429000::numeric, 386100::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/quan-short-jean-nam-stoneveil-form-loose__2__89f486e4edb54543921dcc01cceb4f1e_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-jean-nam-stoneveil-form-loose__2__89f486e4edb54543921dcc01cceb4f1e_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-jean-nam-stoneveil-form-loose__3__862f2899dc324b17becb6dd166c58458_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Urban Track Form Regular', 'Trắng,Đen', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-urban-track-form-regular__4__ae4075a55b204849a8e9b17ee918d6e5_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-urban-track-form-regular__4__ae4075a55b204849a8e9b17ee918d6e5_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-urban-track-form-regular__3__cbff742d744b436bb10953236e7c1c79_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Túi Hộp Warden Form Straight', 'Be Nâu,Rêu,Xám', '29,30,31,32,33,34,36', 549000::numeric, 494100::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-tui-hop-warden-form-straight__1__f2d8623b15154e6cb4f4845b2586b417_large.jpg', '{"Be Nâu":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-tui-hop-warden-form-straight__1__f2d8623b15154e6cb4f4845b2586b417_large.jpg"],"Rêu":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-tui-hop-warden-form-straight__10__0bb97f6d64ae49e880cb5dcbf106b0ce_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-tui-hop-warden-form-straight__9__72919d1888ae49e4b692509942f48912_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Dài Dù Nam Terrain Form Baggy', 'Be Nhạt,Be Đậm,Đen', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/quan-dai-du-nam-terrain-form-baggy__11__e2e31dd747be4791831eeffc677f674f_large.jpg', '{"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-dai-du-nam-terrain-form-baggy__11__e2e31dd747be4791831eeffc677f674f_large.jpg"],"Be Đậm":["https://cdn.hstatic.net/products/1000360022/quan-dai-du-nam-terrain-form-baggy__8__9adcdba64d154fdd8a9f6d7de9c72ef4_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-dai-du-nam-terrain-form-baggy__10__9aea17b664b144f1b9ae25e503e8db50_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Dài Nam Dù Urban Glide Form Straight', 'Đen,Nâu', '29,30,31,32,33,34,36', 499000::numeric, 449100::numeric, 12, 'https://cdn.hstatic.net/products/1000360022/quan-dai-nam-du-urban-glide-form-straight__2__8ca53156012d4ba19c97a6dc38dcf1b1_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-dai-nam-du-urban-glide-form-straight__2__8ca53156012d4ba19c97a6dc38dcf1b1_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-dai-nam-du-urban-glide-form-straight__3__d9a71e12263b48ecb12ab2b5e4be5f12_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài ICON AM Workleisure Form Regular', 'Caro Xám Đen', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 34, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-icon-am-workleisure-form-regular__2__9331414f714b4b468b5a7f7733d6d6c7_large.jpg', '{"Caro Xám Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-icon-am-workleisure-form-regular__2__9331414f714b4b468b5a7f7733d6d6c7_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Ống Ôm Ratchet Straps Form Slim', 'Be Đậm,Kem Xám,Xám Be,Đen,Xám Nhạt,Xanh Đen Kẻ,Xám Đậm,Be Xám', '29,30,31,32,33,34,36', 420000::numeric, 199000::numeric, 14, 'https://cdn.hstatic.net/products/1000360022/thiet_ke_chua_co_ten_1f7563313d924d599abec4cd7b6d2e26_1024x1024_6372f7eb247249109fcc6c2ca3e296fa_large.webp', '{"Be Đậm":["https://cdn.hstatic.net/products/1000360022/thiet_ke_chua_co_ten_1f7563313d924d599abec4cd7b6d2e26_1024x1024_6372f7eb247249109fcc6c2ca3e296fa_large.webp"],"Kem Xám":["https://product.hstatic.net/1000360022/product/id-007884aa_9aca71e1f781475f9b448e1a44306280_large.jpg"],"Xám Be":["https://cdn.hstatic.net/products/1000360022/img_0306_0db322169c2d4eefa2563a420e1ffb6c_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/02__3__f600f2cdc3ff4917af76a39da5e436bb_large.jpg"],"Xám Nhạt":["https://product.hstatic.net/1000360022/product/06__3__3533d57c145d468ebb215ef7cd81637a_large.jpg"],"Xanh Đen Kẻ":["https://product.hstatic.net/1000360022/product/05__4__3248fa443e3740e2a7be55ed7319515d_large.jpg"],"Xám Đậm":["https://product.hstatic.net/1000360022/product/03__5__bb76de75225540c78a417ccfbd3edcbc_large.jpg"],"Be Xám":["https://product.hstatic.net/1000360022/product/07__3__5bbf11726f4247f6bfb7288e4843292b_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Soft Shield Form Boxy', 'Be Xám,Đen', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 15, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-soft-shield-form-boxy__4__4d2a34eb7d174b9b902c6504aca72dfd_large.jpg', '{"Be Xám":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-soft-shield-form-boxy__4__4d2a34eb7d174b9b902c6504aca72dfd_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-soft-shield-form-boxy__6__9ce17c0293fa4b5ab58d129e95c7b8b2_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Dài Nam Linen Coastal Form Baggy', 'Be Nhạt,Be Đậm', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 13, 'https://cdn.hstatic.net/products/1000360022/quan-dai-nam-linen-coastal-form-baggy__3__f4ac93597eca4e13a262118366724237_large.jpg', '{"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-dai-nam-linen-coastal-form-baggy__3__f4ac93597eca4e13a262118366724237_large.jpg"],"Be Đậm":["https://cdn.hstatic.net/products/1000360022/quan-dai-nam-linen-coastal-form-baggy__2__d716ea57f75e45c697bb1699aa1d3821_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Cargo Nam Ranger Form Regular', 'Be,Đen', '29,30,31,32,33,34,36', 429000::numeric, 386100::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/quan-short-cargo-nam-ranger-form-regular__3__a53fe3373972466f91f664c666a9e617_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/quan-short-cargo-nam-ranger-form-regular__3__a53fe3373972466f91f664c666a9e617_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-cargo-nam-ranger-form-regular__2__4d99e1fbd7f64163baa43ddbbe1c7e85_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Lưỡi Trai Nam M&F Signature', 'Xanh Đen', 'Freesize', 299000::numeric, 269100::numeric, 25, 'https://cdn.hstatic.net/products/1000360022/noid0082_10b2b7e7dd134d7cb0c825d9ed6823d5_large.jpg', '{"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/noid0082_10b2b7e7dd134d7cb0c825d9ed6823d5_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Gallery Form Relaxed', 'Họa Tiết Đen', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 13, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-gallery-form-relaxed__2__07b1135a4cfb49a7943c020e7a1a38ab_large.jpg', '{"Họa Tiết Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-gallery-form-relaxed__2__07b1135a4cfb49a7943c020e7a1a38ab_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Vague Flora Form Relaxed', 'Họa Tiết Xanh', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 50, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-vague-flora-form-relaxed37_377f114eb291499481ee4aff4fb94fc9_large.jpg', '{"Họa Tiết Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-vague-flora-form-relaxed37_377f114eb291499481ee4aff4fb94fc9_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Pure Oasis Form Relaxed', 'Họa Tiết', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 38, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-pure-oasis-form-relaxed__3__d28bc044165a4d29b22f933b47836e17_large.jpg', '{"Họa Tiết":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-pure-oasis-form-relaxed__3__d28bc044165a4d29b22f933b47836e17_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Bucket Nam Goofy Easy Day', 'Xanh Rêu', 'Freesize', 329000::numeric, 296100::numeric, 26, 'https://cdn.hstatic.net/products/1000360022/noid0089_2835cd6d9a9d4eae9651040d54a52cf1_large.jpg', '{"Xanh Rêu":["https://cdn.hstatic.net/products/1000360022/noid0089_2835cd6d9a9d4eae9651040d54a52cf1_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Mickey Checked Form Regular', 'Be Phối Xanh', 'S,M,L,XL,XXL', 479000::numeric, 399000::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-mickey-checked-form-regular__2__f3c743450964491da6002ead39d89e3b_large.jpg', '{"Be Phối Xanh":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-mickey-checked-form-regular__2__f3c743450964491da6002ead39d89e3b_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Pluto Retro Marine Form Boxy', 'Xanh Dương', 'S,M,L,XL,XXL', 429000::numeric, 299000::numeric, 50, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-pluto-retro-marine-form-boxy__2__e94440a8b194436bb22e17b4d40199e6_large.jpg', '{"Xanh Dương":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-pluto-retro-marine-form-boxy__2__e94440a8b194436bb22e17b4d40199e6_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Disney Mighty Mickey Goal Form Boxy', 'Sọc Đen Đỏ', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 12, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-disney-mighty-mickey-goal-form-boxy__2__343ee0e3efd1459aa3a561eec85bbe98_large.jpg', '{"Sọc Đen Đỏ":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-disney-mighty-mickey-goal-form-boxy__2__343ee0e3efd1459aa3a561eec85bbe98_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Classic Green Goof Form Relaxed', 'Trắng', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 40, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-classic-green-goof-form-relaxed__9__9481f07f2e9d4815b13b84886a306b93_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-classic-green-goof-form-relaxed__9__9481f07f2e9d4815b13b84886a306b93_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Donald Emblem Form Relaxed', 'Xanh Đậm', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-donald-emblem-form-relaxed__2__9d3f8c34d06042fbaef1cc27d99872b8_large.jpg', '{"Xanh Đậm":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-donald-emblem-form-relaxed__2__9d3f8c34d06042fbaef1cc27d99872b8_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Hybrid Form Straight', 'Be,Nâu,Đen', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 36, 'https://cdn.hstatic.net/products/1000360022/uan-kaki-nam-hybrid-form-straight05_8bd6bff24db6421ab1ace5adb1dca813_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/uan-kaki-nam-hybrid-form-straight05_8bd6bff24db6421ab1ace5adb1dca813_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/uan-kaki-nam-hybrid-form-straight09_2fa21a62b8d345cc8881636de659e7bb_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-hybrid-form-straight__5__d874677f4633467180c2a93761f37672_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Ramen Club Form Regular', 'Đen', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 34, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-ramen-club-form-regular27_a98a589b42064aa2bade6ead3cb072f5_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-ramen-club-form-regular27_a98a589b42064aa2bade6ead3cb072f5_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam 5-Pocket Form Straight', 'Đen,Be', '29,30,31,32,33,34,36', 549000::numeric, 494100::numeric, 50, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-5-pocket-form-straight__2__ef4a1719fa2c4adcbd4ae64d242a1313_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-5-pocket-form-straight__2__ef4a1719fa2c4adcbd4ae64d242a1313_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-5-pocket-form-straight__3__709003bcc27a4219a703a7809e912e1f_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Linen Zervan Form Straight', 'Be,Đen', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 34, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-linen-zervan-form-straight__3__175d54b879fc49d693c4e9ffb7044a9e_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-linen-zervan-form-straight__3__175d54b879fc49d693c4e9ffb7044a9e_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-linen-zervan-form-straight__2__9a58052cff934db4bb0c523f91976fe5_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Dark Smoke Form Relaxed', 'Họa Tiết', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 49, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-dark-smoke-form-relaxed__3__a6eff9ce9f2a4b6e824eb83a122f2b4b_large.jpg', '{"Họa Tiết":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-dark-smoke-form-relaxed__3__a6eff9ce9f2a4b6e824eb83a122f2b4b_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Len Nam Softline Form Regular', 'Xám,Trắng,Đen', 'S,M,L,XL,XXL', 399000::numeric, 299000::numeric, 41, 'https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-softline-form-regular__6__401bdc8b8ef04730b80544015b28374c_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-softline-form-regular__6__401bdc8b8ef04730b80544015b28374c_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-softline-form-regular__4__7a69307a46bb4003817f58eb300a4c6c_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-len-nam-softline-form-regular__5__e8130b30875342bcab25c18032cf321b_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Rustic Nomad Form Baggy', 'Xám', '29,30,31,32,33,34,36', 579000::numeric, 521100::numeric, 16, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-rustic-nomad-form-baggy__2__a642f29ec1e9497390d2b1b76c8e3d70_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-rustic-nomad-form-baggy__2__a642f29ec1e9497390d2b1b76c8e3d70_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Jeans Nam Rigid Form Slim', 'Trắng,Đen', '29,30,31,32,33,34,36', 390000::numeric, 351000::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/quan-short-jeans-nam-rigid-form-slim__5__6a28bba0f79f4064bc1e50cc513f624b_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-short-jeans-nam-rigid-form-slim__5__6a28bba0f79f4064bc1e50cc513f624b_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-jeans-nam-rigid-form-slim__3__57a5eb9e6e154802b2a7161bb7635996_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Club Of Freedom Form Regular', 'Trắng,Xám', 'S,M,L,XL,XXL', 349000::numeric, 279000::numeric, 15, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-club-of-freedom-form-regular__6__7b1c8131529f4e61b35a2eb07289573f_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-club-of-freedom-form-regular__6__7b1c8131529f4e61b35a2eb07289573f_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-club-of-freedom-form-regular__4__5105dad1eede4cb6be883f5844b3af56_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Coastal Championship Form Regular', 'Trắng', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 12, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-coastal-championship-form-regular__3__0c0db8bf03fa4f96b5c7f2ff31efbf1f_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-coastal-championship-form-regular__3__0c0db8bf03fa4f96b5c7f2ff31efbf1f_large.jpg"]}'::jsonb),
        ('Quần', 'Combo 2 Quần Boxer Nam Procool Breeze Form Boxer Trunks', 'Combo Đen Xám,Combo Đen Xanh', '29,30,31,32,33,34,36', 239000::numeric, 215100::numeric, 18, 'https://cdn.hstatic.net/products/1000360022/1__f81b2d87d2bd4b179b457edb6a44f928_large.jpg', '{"Combo Đen Xám":["https://cdn.hstatic.net/products/1000360022/1__f81b2d87d2bd4b179b457edb6a44f928_large.jpg"],"Combo Đen Xanh":["https://cdn.hstatic.net/products/1000360022/2_e7f3ba325b694f9a96c4d969f2c9c732_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Obscure Form Straight', 'Đen,Nâu,Be', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-obscure-form-straight__7__f02d9e3306ed49558378e42909777bbe_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-obscure-form-straight__7__f02d9e3306ed49558378e42909777bbe_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-obscure-form-straight__8__de94547988b84ec086ee9c070a8be6c9_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-obscure-form-straight__6__f86ccda4566144cca40f288a00ef440e_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Len Black Ace Form Regular', 'Đen', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 29, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-len-black-ace-form-regular__3__07d5e7f8c8b54a7ea8c3cfabe337d83b_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-len-black-ace-form-regular__3__07d5e7f8c8b54a7ea8c3cfabe337d83b_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Marvel Spider-Man Night Script Form Regular', 'Đen,Trắng,Đỏ', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 37, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-marvel-spider-man-night-script-form-regular__4__5f0c090e2078408985502239d04d519b_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-marvel-spider-man-night-script-form-regular__4__5f0c090e2078408985502239d04d519b_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-marvel-spider-man-night-script-form-regular__3__d5e5024cf4f147a9bcbef3a123f4de0e_large.jpg"],"Đỏ":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-marvel-spider-man-night-script-form-regular__1__3c42124d4c434ddeb51f1cc82d478ef6_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Marvel Spider-Man Webline Form Regular', 'Trắng,Đỏ', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marvel-webline-form-regular__4__f93e32bbbb6444adb1fcb64b23596717_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marvel-webline-form-regular__4__f93e32bbbb6444adb1fcb64b23596717_large.jpg"],"Đỏ":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-marvel-webline-form-regular__2__46c2ec466d8647dba5b943b57bd1cfeb_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Breezy Form Boxy', 'Sọc Xanh', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 10, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-breezy-form-boxy__3__f2bd0e51c3034d8d9895628eb9757a04_large.jpg', '{"Sọc Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-breezy-form-boxy__3__f2bd0e51c3034d8d9895628eb9757a04_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Fadeline Form Regular', 'Xanh Nhạt', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 25, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-fadeline-form-regular__2__61920f77139f4ca19c736dca113b4f35_large.jpg', '{"Xanh Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-fadeline-form-regular__2__61920f77139f4ca19c736dca113b4f35_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Stride Form Regular', 'Xanh,Xanh Đen,Xám', '29,30,31,32,33,34,36', 379000::numeric, 341100::numeric, 32, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-stride-form-regular__2__5e8f53a13c4541efb55b8916f2326ccc_large.jpg', '{"Xanh":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-stride-form-regular__2__5e8f53a13c4541efb55b8916f2326ccc_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-stride-form-regular__3__57a9a040d35441978980e30bbae918b2_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-stride-form-regular__4__8aeb737d3ffa447dbff210d9d8e84d40_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Kaki Nam Sand Drift Form Regular', 'Nâu Rêu,Xám,Đen', '29,30,31,32,33,34,36', 349000::numeric, 314100::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-sand-drift-form-regular__2__7a666e3dec5d4cc08c87610255d583d1_large.jpg', '{"Nâu Rêu":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-sand-drift-form-regular__2__7a666e3dec5d4cc08c87610255d583d1_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-sand-drift-form-regular__4__ed23706f07ef4c11b0ec56518cc64762_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-sand-drift-form-regular__5__99af819c79df4a92ad75b51610a3eac2_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Tanktop Nam Coastal Knit Form Relaxed', 'Kem', 'S,M,L,XL,XXL', 249000::numeric, 99000::numeric, 37, 'https://cdn.hstatic.net/products/1000360022/thiet_ke_chua_co_ten__2__cf6bdc2f3a62442583603172f60e0fdb_large.jpg', '{"Kem":["https://cdn.hstatic.net/products/1000360022/thiet_ke_chua_co_ten__2__cf6bdc2f3a62442583603172f60e0fdb_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Frontier Form Regular', 'Đỏ Cam Wash,Đen Wash', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-frontier-form-regular__5__83b03c962bf54c00b4b9e53b93428299_large.jpg', '{"Đỏ Cam Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-frontier-form-regular__5__83b03c962bf54c00b4b9e53b93428299_large.jpg"],"Đen Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-frontier-form-regular__4__8ff6fd750a054928abd83ea09ec2c875_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Ballpark Form Regular', 'Đen Wash', 'S,M,L,XL,XXL', 379000::numeric, 299000::numeric, 32, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-ballpark-form-regular__2__2f4997e274384e1cb454cda86f4e76a0_large.jpg', '{"Đen Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-ballpark-form-regular__2__2f4997e274384e1cb454cda86f4e76a0_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Sun Seeker Form Regular', 'Xám', 'S,M,L,XL,XXL', 329000::numeric, 149000::numeric, 25, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-sun-seeker-form-regular__2__f9c08d13991345e2b86df0cbc4f6b24f_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-sun-seeker-form-regular__2__f9c08d13991345e2b86df0cbc4f6b24f_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Midnight Sushi Form Regular', 'Xanh Đen', 'S,M,L,XL,XXL', 329000::numeric, 279000::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-midnight-sushi-form-regular__3__8b1e579efd934941a46837bdcb9f2ae4_large.jpg', '{"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-midnight-sushi-form-regular__3__8b1e579efd934941a46837bdcb9f2ae4_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Coastal Voyage Form Regular', 'Trắng,Nâu', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 26, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-coastal-voyage-form-regular__4__0ba9581da75d43dabf1ad3c3dd79d426_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-coastal-voyage-form-regular__4__0ba9581da75d43dabf1ad3c3dd79d426_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-coastal-voyage-form-regular__2__e578c6cf02c54ff6a62bf9fb8fae593e_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Granite Horizon Form Regular', 'Trắng Kem,Xanh Rêu', 'S,M,L,XL,XXL', 329000::numeric, 279000::numeric, 23, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-granite-horizon-form-regular__5__e472fccd4e1c42eda7afae0eeb0c6342_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-granite-horizon-form-regular__5__e472fccd4e1c42eda7afae0eeb0c6342_large.jpg"],"Xanh Rêu":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-granite-horizon-form-regular__6__01c46317ee694deebebf7c73b7485967_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Bear Team Form Regular', 'Trắng,Đen,Xanh Đen', 'S,M,L,XL,XXL', 329000::numeric, 279000::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-bear-team-form-regular__1__a1892fbeae004f1c8ecb6d3d4c1b46eb_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-bear-team-form-regular__1__a1892fbeae004f1c8ecb6d3d4c1b46eb_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-bear-team-form-regular__3__461e69758bce4299a11095068bc4b0fa_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-bear-team-form-regular__4__52916345bb554629b76a64e5ad876ffb_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Retro Cooler Form Regular', 'Xanh Đen,Trắng', 'S,M,L,XL,XXL', 329000::numeric, 279000::numeric, 49, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-retro-cooler-form-regular__4__8360f3cfcf32473aa9cf8d4e4ffd7469_large.jpg', '{"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-retro-cooler-form-regular__4__8360f3cfcf32473aa9cf8d4e4ffd7469_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-retro-cooler-form-regular__3__241fbdb32425439ea757a10ffa0c9f5d_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Urban Line Form Regular', 'Kem Sọc Đen', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 14, 'https://cdn.hstatic.net/products/1000360022/_o_polo_nam_urban_line_form_regular__3__9ccb250e6a2744f5bceebb6f42f6ff85_large.jpg', '{"Kem Sọc Đen":["https://cdn.hstatic.net/products/1000360022/_o_polo_nam_urban_line_form_regular__3__9ccb250e6a2744f5bceebb6f42f6ff85_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Archive Mode Form Boxy', 'Đen Wash', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 11, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-archive-mode-form-boxy45_10183170391d4ede8194248b48ac8cb8_large.jpg', '{"Đen Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-archive-mode-form-boxy45_10183170391d4ede8194248b48ac8cb8_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Homefield Form Regular', 'Trắng', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 30, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-homefield-form-regular32_6e780ac5a22d4b77bfb96629ba416927_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-homefield-form-regular32_6e780ac5a22d4b77bfb96629ba416927_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Monarch Form Regular', 'Trắng,Đen,Nâu,Xanh Đen', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 41, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-monarch-form-regular__3__7297daa37d464f0081612ab53628ab91_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-monarch-form-regular__3__7297daa37d464f0081612ab53628ab91_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-monarch-form-regular__6__c2011c6062394d52bde25a684368251e_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-monarch-form-regular__4__61a1fbcce1b04aff8d471581777ead7d_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-monarch-form-regular__2__2122ce9d4ab0441897ccd531adfeafb1_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Prestige Form Regular', 'Nâu,Xanh Đen', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 25, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-prestige-form-regular__2__a63084eb618d41ec822b1476c4b860b8_large.jpg', '{"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-prestige-form-regular__2__a63084eb618d41ec822b1476c4b860b8_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-prestige-form-regular__4__d1d82f651aab475daa50f429546ee385_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Midnight Garden Form Relaxed', 'Họa Tiết', 'S,M,L,XL,XXL', 349000::numeric, 279000::numeric, 28, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-midnight-garden-form-relaxed__3__3e44eab5603b4872ae6ec41550d12dd8_large.jpg', '{"Họa Tiết":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-midnight-garden-form-relaxed__3__3e44eab5603b4872ae6ec41550d12dd8_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Airsoft Form Slim', 'Đen,Trắng,Xám,Xanh Đen', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 36, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-airsoft-form-slim__5__fbe4a2e45b824992aa50fc7d2ba2c26c_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-airsoft-form-slim__5__fbe4a2e45b824992aa50fc7d2ba2c26c_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-airsoft-form-slim__2__7725143a2799469699fc87701eeb6c67_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-airsoft-form-slim__9__904bbf92bb1945b7a25613fd649175aa_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-airsoft-form-slim__3__d20b4915b67347b5b3e655c5d07ab3c2_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Blanko Form Slim', 'Trắng,Đen', 'S,M,L,XL,XXL', 429000::numeric, 349000::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-blanko-form-slim896_a6ccf271708547e8aba2df916c4cb8c8_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-blanko-form-slim896_a6ccf271708547e8aba2df916c4cb8c8_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-blanko-form-slim892_b7d805cd2a954df2bd1ccf6a9812b5c7_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Whirling Petals Form Relaxed', 'Họa Tiết Nâu Kem', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 34, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-whirling-petals-form-relaxed__3__ae8fe963562d416ab186415334e57c74_large.jpg', '{"Họa Tiết Nâu Kem":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-whirling-petals-form-relaxed__3__ae8fe963562d416ab186415334e57c74_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Wildbloom Form Relaxed', 'Họa Tiết Xanh Kem', 'S,M,L,XL,XXL', 349000::numeric, 279000::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-wildbloom-form-relaxed__2__b53957d13c8b4e7c8ff1692420ddcb98_large.jpg', '{"Họa Tiết Xanh Kem":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-wildbloom-form-relaxed__2__b53957d13c8b4e7c8ff1692420ddcb98_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Tropical Mono Form Regular', 'Xanh,Vàng,Xám', '29,30,31,32,33,34,36', 299000::numeric, 99000::numeric, 30, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-tropical-mono-form-regular49_825fc6b4e8004c569720403872413341_large.jpg', '{"Xanh":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-tropical-mono-form-regular49_825fc6b4e8004c569720403872413341_large.jpg"],"Vàng":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-tropical-mono-form-regular40_e0bdc5e4df054abb95b92d474e2f33ec_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-tropical-mono-form-regular43_ed8b1aa8dfd346328ca7f86b3c71a967_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Calmstride Form Slim', 'Đen,Xanh Đen,Be Nâu,Xám', '29,30,31,32,33,34,36', 499000::numeric, 449100::numeric, 40, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-calmstride-form-slim6_f6a0c740023944fabe1ba1e6723a8f45_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-calmstride-form-slim6_f6a0c740023944fabe1ba1e6723a8f45_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-calmstride-form-slim4_9f38caf8a89d4f5b85fae583508d29cf_large.jpg"],"Be Nâu":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-calmstride-form-slim9_0142e0558541496ab842e7ed588a8a1d_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-calmstride-form-slim81_c0994b3a29764d4985a18dc38bf4d8a2_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Bucket Nam Urban Relic', 'Xanh Đậm,Xám Đậm', 'Freesize', 279000::numeric, 149000::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/non-bucket-nam-urban-relic54_02eccd768f16413fbbe27ff022f50acf_large.jpg', '{"Xanh Đậm":["https://cdn.hstatic.net/products/1000360022/non-bucket-nam-urban-relic54_02eccd768f16413fbbe27ff022f50acf_large.jpg"],"Xám Đậm":["https://cdn.hstatic.net/products/1000360022/non-bucket-nam-urban-relic52_d1eaab780ab7454bbdaf75dd5d18837c_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Regal Form Oversized', 'Trắng Kem,Be Nhạt,Đỏ Cam,Xám,Đen', 'S,M,L,XL,XXL', 299000::numeric, 269100::numeric, 16, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-regal-form-oversized05_245b821039e04828b88d55779aeeaebc_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-regal-form-oversized05_245b821039e04828b88d55779aeeaebc_large.jpg"],"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-regal-form-oversized09_90645a2dd2dd4f029279a33a77f4360e_large.jpg"],"Đỏ Cam":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-regal-form-oversized00_b3fe495f8fe9489c822a52d083b1f250_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-regal-form-oversized97_818ff0dd9d87413596a4699fd2da0f09_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-regal-form-oversized12_a1e99a78bdd04cea8d93dd46a83b9b50_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Precision Form Regular', 'Trắng Kem', 'S,M,L,XL,XXL', 329000::numeric, 279000::numeric, 18, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-precision-form-regular41_dabf1262621b432ebf1fbdd2728b4a2f_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-precision-form-regular41_dabf1262621b432ebf1fbdd2728b4a2f_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Archive Form Regular', 'Xanh,Đen', 'S,M,L,XL,XXL', 329000::numeric, 279000::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-archive-form-regular7_92f86dcd02f84fa1803efd4a7c654fe0_large.jpg', '{"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-archive-form-regular7_92f86dcd02f84fa1803efd4a7c654fe0_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-archive-form-regular5_883a778a7e5d4d43bc0211faa90648a0_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Frame Form Regular', 'Trắng Kem', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-frame-form-regular__2__186167b4520c4ce4aa565ff046782ae2_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-frame-form-regular__2__186167b4520c4ce4aa565ff046782ae2_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Vantage Form Regular', 'Đen,Trắng,Be', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 37, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-vantage-form-regular__11__dcaaf39e93d84972a4a5ad640bced51a_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-vantage-form-regular__11__dcaaf39e93d84972a4a5ad640bced51a_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-vantage-form-regular__8__e3bbd1e8a6d146e8be30322add452cce_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-vantage-form-regular__9__291aafefc59449e98cb87d9f801ff951_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Textured Knit Form Regular', 'Kem,Đen', 'S,M,L,XL,XXL', 379000::numeric, 299000::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/img_3773_e66995eb75754b1a8aba1cc5195d4a75_large.jpg', '{"Kem":["https://cdn.hstatic.net/products/1000360022/img_3773_e66995eb75754b1a8aba1cc5195d4a75_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-textured-knit-form-regular46_a0a11d94a9b34ba39fdf3315b51edae9_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Tanktop Nam Blackcourt Form Relaxed', 'Đen,Trắng', 'S,M,L,XL,XXL', 299000::numeric, 149000::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/ao-tanktop-nam-blackcourt-form-relaxed35_83cd497dff0d4682a9b33cf330fb49e1_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-tanktop-nam-blackcourt-form-relaxed35_83cd497dff0d4682a9b33cf330fb49e1_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-tanktop-nam-blackcourt-form-relaxed37_3e82039b78ad4ec79b7f1a08ee678a9a_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Imperial Form Regular', 'Be', 'S,M,L,XL,XXL', 399000::numeric, 329000::numeric, 16, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-icondenim-imperial66_9feb2dae3a34436192bfa60fc5a31032_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-icondenim-imperial66_9feb2dae3a34436192bfa60fc5a31032_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Arctic Stripe Form Regular', 'Be,Xanh', 'S,M,L,XL,XXL', 379000::numeric, 299000::numeric, 40, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-arctic-stripe-form-regular__3__5662aaee3e5541559f69d3b7003ade29_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-arctic-stripe-form-regular__3__5662aaee3e5541559f69d3b7003ade29_large.jpg"],"Xanh":["https://cdn.hstatic.net/products/1000360022/img_9983_87413cb5f08f4005816ed27f1a809c87_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Sanctum Form Relaxed Boxer Shorts', 'Combo Xanh,Combo Đen Xám,Combo Trắng Đen', '29,30,31,32,33,34,36', 399000::numeric, 359100::numeric, 41, 'https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-sanctum-form-relaxed-boxer-shorts4_60655235fe234469923428005468be11_large.jpg', '{"Combo Xanh":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-sanctum-form-relaxed-boxer-shorts4_60655235fe234469923428005468be11_large.jpg"],"Combo Đen Xám":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-sanctum-form-relaxed-boxer-shorts2_5eb92e4d75c04f0699c69eecb2f0d34b_large.jpg"],"Combo Trắng Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-sanctum-form-relaxed-boxer-shorts1_ba10f66bed0a4e678ea3522ee380a576_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Pique Heatwave Form Regular', 'Be,Nâu,Đen,Rêu', '29,30,31,32,33,34,36', 349000::numeric, 314100::numeric, 31, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-pique-heatwave-form-regular67_7362ea4983a64219bf4c55bf90d54fee_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-pique-heatwave-form-regular67_7362ea4983a64219bf4c55bf90d54fee_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-pique-heatwave-form-regular75_fd746e78d1a24da08a845df88377f7f7_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-pique-heatwave-form-regular72_1bff1dc04bf74276b241f2a0973a6d19_large.jpg"],"Rêu":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-pique-heatwave-form-regular77_8c345411d8984df8a6626e888ca69fe3_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Golden Squad Form Boxy', 'Vàng', 'S,M,L,XL,XXL', 149000::numeric, NULL::numeric, 45, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-golden-squad-form-boxy06_37d0710cc84b42bbadd2819043f0a6f5_large.jpg', '{"Vàng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-golden-squad-form-boxy06_37d0710cc84b42bbadd2819043f0a6f5_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Túi Tote Nam Summer Club', 'Sọc Xanh Trắng', 'Freesize', 199000::numeric, NULL::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/tui-tote-nam-summer-club4_65f854cffed5409abbf01b17016778c9_large.jpg', '{"Sọc Xanh Trắng":["https://cdn.hstatic.net/products/1000360022/tui-tote-nam-summer-club4_65f854cffed5409abbf01b17016778c9_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Riviera Knit Form Relaxed', 'Trắng Kem,Nâu,Đen', 'S,M,L,XL,XXL', 349000::numeric, 279000::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-riviera-knit-form-relaxe35_b8009af7b9cb489f8b76070ae0b0fb4c_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-riviera-knit-form-relaxe35_b8009af7b9cb489f8b76070ae0b0fb4c_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-riviera-knit-form-relaxe30_3e68d82aa81a461ab006aa989193c9da_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-riviera-knit-form-relaxe37_f15e53ebcd7a494993743a68e3a4860f_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Lưỡi Trai Nam Urban Pinstripe', 'Sọc Xanh Trắng', 'Freesize', 279000::numeric, 251100::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-icondenim-urban-pinstripe02_a0b1bbec57364e8d8f96bb62fbbd1580_large.jpg', '{"Sọc Xanh Trắng":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-icondenim-urban-pinstripe02_a0b1bbec57364e8d8f96bb62fbbd1580_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Combo 3 Vớ Nam Low-Cut Silent Step', 'Combo Trắng,Combo Đen', 'Freesize', 89000::numeric, 80100::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/combo-3-vo-nam-low-cut-silent-step099_ccbf8e4e3da944ffac5a3fea8b31c13c_large.jpg', '{"Combo Trắng":["https://cdn.hstatic.net/products/1000360022/combo-3-vo-nam-low-cut-silent-step099_ccbf8e4e3da944ffac5a3fea8b31c13c_large.jpg"],"Combo Đen":["https://cdn.hstatic.net/products/1000360022/combo-3-vo-nam-low-cut-silent-step112_1ef3cdd9f67946288f015f1a5b99c61b_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Vớ Crew Nam Sunstep', 'Trắng,Xanh Nhạt', 'Freesize', 39000::numeric, 35100::numeric, 15, 'https://cdn.hstatic.net/products/1000360022/vo-crew-nam-sunstep98_9422c1119e53444bb3ae2754de3517d0_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/vo-crew-nam-sunstep98_9422c1119e53444bb3ae2754de3517d0_large.jpg"],"Xanh Nhạt":["https://cdn.hstatic.net/products/1000360022/vo-crew-nam-sunstep94_d2176cb30f1e4823b35f6d7e827316cf_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Combo 3 Vớ Nam No-Show Pure Ease', 'Combo Trắng,Combo Đen', 'Freesize', 89000::numeric, 80100::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/combo-3-vo-nam-no-show-pure-ease18_8f4780f850c04fd78230b5ae0d02b986_large.jpg', '{"Combo Trắng":["https://cdn.hstatic.net/products/1000360022/combo-3-vo-nam-no-show-pure-ease18_8f4780f850c04fd78230b5ae0d02b986_large.jpg"],"Combo Đen":["https://cdn.hstatic.net/products/1000360022/combo-3-vo-nam-no-show-pure-ease19_7545466e12e440168c159f9140542b6d_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Combo 3 Vớ Crew Nam Understate', 'Combo Trắng,Combo Đen', 'Freesize', 99000::numeric, 89100::numeric, 30, 'https://cdn.hstatic.net/products/1000360022/vo-crew-nam-understate66_d427b28c6328457aab4aad9f1b052225_large.jpg', '{"Combo Trắng":["https://cdn.hstatic.net/products/1000360022/vo-crew-nam-understate66_d427b28c6328457aab4aad9f1b052225_large.jpg"],"Combo Đen":["https://cdn.hstatic.net/products/1000360022/vo-crew-nam-understate65_b884e18f4359415eb491fad02e766941_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Combo 3 Vớ Crow Nam Inner Ease', 'Combo Trắng,Combo Đen', 'Freesize', 119000::numeric, 107100::numeric, 19, 'https://cdn.hstatic.net/products/1000360022/vo-crow-nam-inner-ease9992_03197e44ebe74c54b767abf3a56eae79_large.jpg', '{"Combo Trắng":["https://cdn.hstatic.net/products/1000360022/vo-crow-nam-inner-ease9992_03197e44ebe74c54b767abf3a56eae79_large.jpg"],"Combo Đen":["https://cdn.hstatic.net/products/1000360022/vo-crow-nam-inner-ease9993_cbd816ca128849b983d80d60eb55bd19_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Combo 3 Vớ Nam Ankle Inner Ease', 'Combo Trắng,Combo Đen', 'Freesize', 99000::numeric, 89100::numeric, 33, 'https://cdn.hstatic.net/products/1000360022/vo-nam-ankle-inner-ease31_6b38c6f3d0594373a9f7c7fa61944c81_large.jpg', '{"Combo Trắng":["https://cdn.hstatic.net/products/1000360022/vo-nam-ankle-inner-ease31_6b38c6f3d0594373a9f7c7fa61944c81_large.jpg"],"Combo Đen":["https://cdn.hstatic.net/products/1000360022/vo-nam-ankle-inner-ease33_5564b869d1a249049da39d4cd437a21a_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Original Quality Form Boxy', 'Xám Xanh', 'S,M,L,XL,XXL', 429000::numeric, 386100::numeric, 34, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-original-quality-form-boxy33_d5c1582312d2486aa99679b7ece7ab24_large.jpg', '{"Xám Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-original-quality-form-boxy33_d5c1582312d2486aa99679b7ece7ab24_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Sandveil Form Regular', 'Trắng,Xanh Đen,Nâu', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 26, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-sandveil-form-regular91_b73ab4d4810b45e9b86ec066b6fa2f8f_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-sandveil-form-regular91_b73ab4d4810b45e9b86ec066b6fa2f8f_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-sandveil-form-regular93_5574e0e566c64d2dbbf424a44964657d_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-sandveil-form-regular98_35664c40d77a4a8f959e2a8846259516_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Striped Form Regular', 'Sọc Xanh Nhạt,Sọc Xanh Đậm', '29,30,31,32,33,34,36', 379000::numeric, 299000::numeric, 20, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-striped-form-regular58_0ce5152786c941dab8a78b8254ca2ac5_large.jpg', '{"Sọc Xanh Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-striped-form-regular58_0ce5152786c941dab8a78b8254ca2ac5_large.jpg"],"Sọc Xanh Đậm":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-striped-form-regular60_4c8b72e8ae0142ac92744b45cad6955b_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Fishing Form Regular ATID0754', 'Tím Wash', 'S,M,L,XL,XXL', 349000::numeric, 149000::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-fishing-form-regular3776_174f67e5121b48909bead255d825280b_large.jpg', '{"Tím Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-fishing-form-regular3776_174f67e5121b48909bead255d825280b_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Summer Never Ends Form Boxy', 'Xám Wash', 'S,M,L,XL,XXL', 379000::numeric, 299000::numeric, 22, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-summer-never-ends-form-boxy40_027ca4967cf0425e80075f668d3b4ced_large.jpg', '{"Xám Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-summer-never-ends-form-boxy40_027ca4967cf0425e80075f668d3b4ced_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Tanktop Nam Steel Fade Form Regular', 'Xám Wash', 'S,M,L,XL,XXL', 299000::numeric, 149000::numeric, 31, 'https://cdn.hstatic.net/products/1000360022/ao-tanktop-nam-steel-fade-form-regular9187_fc8f7de94c2246b8a790f0c7950b98e2_large.jpg', '{"Xám Wash":["https://cdn.hstatic.net/products/1000360022/ao-tanktop-nam-steel-fade-form-regular9187_fc8f7de94c2246b8a790f0c7950b98e2_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Soft Mark Form Baggy', 'Trắng Sọc Xám', '29,30,31,32,33,34,36', 329000::numeric, 249000::numeric, 31, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-soft-mark-form-baggy64_6ac493ba46b14d6f9be4f9aaa5c05e72_large.jpg', '{"Trắng Sọc Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-soft-mark-form-baggy64_6ac493ba46b14d6f9be4f9aaa5c05e72_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Stonefade Form Straight', 'Xanh Đậm Wash', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 26, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-stonefade-form-straight_55743c9c515c4207a41c08eb8622a544_large.jpg', '{"Xanh Đậm Wash":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-stonefade-form-straight_55743c9c515c4207a41c08eb8622a544_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Fadeline Form Baggy', 'Xám Kem Wash', '29,30,31,32,33,34,36', 579000::numeric, 449000::numeric, 12, 'https://cdn.hstatic.net/products/1000360022/00005638_3047f6a19bb5472faed8575a40f9bba5_large.jpg', '{"Xám Kem Wash":["https://cdn.hstatic.net/products/1000360022/00005638_3047f6a19bb5472faed8575a40f9bba5_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam ProCOOL Luxe Chrome Form Slim', 'Đen,Trắng,Xám Rêu,Be,Xanh', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 31, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-procool-luxe-chrome-form-slim__12__cf186dd280e94b69824faa11b64036d6_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-procool-luxe-chrome-form-slim__12__cf186dd280e94b69824faa11b64036d6_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-procool-luxe-chrome-form-slim__8__5525e96b2b5c4c1fa50ac46bc0b1a8c8_large.jpg"],"Xám Rêu":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-procool-luxe-chrome-form-slim__13__ce2861d3aba24d09851a664269e7915b_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-procool-luxe-chrome-form-slim__9__868964560be040d289a36441dc3a9df3_large.jpg"],"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-procool-luxe-chrome-form-slim__11__c31278385da2481fb0638a62ea821dad_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Chino Neat Form Slim', 'Be,Nâu,Trắng,Đen', '29,30,31,32,33,34,36', 379000::numeric, 341100::numeric, 14, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-chino-neat-form-slim68_79e99354b0e34685b17a634dc07fe581_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-chino-neat-form-slim68_79e99354b0e34685b17a634dc07fe581_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-chino-neat-form-slim70_a606f63c79054334ba65c2775932ee6f_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-chino-neat-form-slim63_4167747b2cc444c0a78618529fe5c1c6_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-chino-neat-form-slim67_aa6b355cebe24eb0a781337423ef7200_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Linen Nam Azura Form Regular', 'Trắng,Be,Xanh Đen,Đen', '29,30,31,32,33,34,36', 379000::numeric, 341100::numeric, 10, 'https://cdn.hstatic.net/products/1000360022/quan-short-linen-nam-azura-form-regular72_415aefb146014d25a3803217ec5236eb_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-short-linen-nam-azura-form-regular72_415aefb146014d25a3803217ec5236eb_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-short-linen-nam-azura-form-regular75_e5a541e77fb8489583a4409326597834_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-linen-nam-azura-form-regular78_b24c32f1847f45ffb2a8975e5e4c2868_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-linen-nam-azura-form-regular70_7350c626b1124d6b9c40faece0838316_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Fluid Mark Form Relaxed', 'Họa Tiết', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 13, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-fluid-mark-form-relaxed69_9a33be30b8e945aa9915e6da96c0e33e_large.jpg', '{"Họa Tiết":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cuban-fluid-mark-form-relaxed69_9a33be30b8e945aa9915e6da96c0e33e_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Lưỡi Trai Nam Intials', 'Be Nhạt,Đen,Xanh Lá', 'Freesize', 249000::numeric, 224100::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-intials12_e05d5fe1b2e14859aa8038deea40a6af_large.jpg', '{"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-intials12_e05d5fe1b2e14859aa8038deea40a6af_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-intials05_7ff2ffa41a3b49029fc07be045ade23e_large.jpg"],"Xanh Lá":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-intials07_08b39fe1725c42af912c6ca096bc3af9_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Atelier Form Regular', 'Trắng', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 50, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-atelier-form-regular27_4a4843013d0a423da1db904710a59d02_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-atelier-form-regular27_4a4843013d0a423da1db904710a59d02_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Old Memories Form Regular', 'Be', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 11, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-old-memories-form-regular9267_161f8ecd58974239a050319c832f62c0_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-old-memories-form-regular9267_161f8ecd58974239a050319c832f62c0_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Blue Paradise Form Regular', 'Trắng', 'S,M,L,XL,XXL', 329000::numeric, 279000::numeric, 28, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-blue-paradise-form-regular2_c2839b73c8bb424e996128fc96dd0986_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-blue-paradise-form-regular2_c2839b73c8bb424e996128fc96dd0986_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Standard Form Regular', 'Xanh Đen,Đen,Trắng Kem,Be,Tím', 'S,M,L,XL,XXL', 249000::numeric, 224100::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/img_3851_0920b6221ec3445ebdd6bc3fe0af8f35_large.jpg', '{"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/img_3851_0920b6221ec3445ebdd6bc3fe0af8f35_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-standard-form-regular51_e06bf17c6c164168bf11f1028bcce4c8_large.jpg"],"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-standard-form-regular54_c50586c0a1c6459189a722a5ce09de19_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-standard-form-regular56_520ae6ee61ee4b738b0b4bf3441bcd50_large.jpg"],"Tím":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-standard-form-regular49_6604cb349f014e989166d1b37dd6e435_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Linen Cuban Sandrift Form Relaxed', 'Trắng,Nâu Nhạt,Xám Nhạt,Đen', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-linen-cuban-sandrift-form-relaxed-4_28f83e779a79481180171a848108f382_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-linen-cuban-sandrift-form-relaxed-4_28f83e779a79481180171a848108f382_large.jpg"],"Nâu Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-linen-cuban-sandrift-form-relaxed-1_3dd7ec440d8a4534b0bb5b808b082713_large.jpg"],"Xám Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-linen-cuban-sandrift-form-relaxed-3_60832ef9ba8a441ea3457024ec3ff908_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-linen-cuban-sandrift-form-relaxed-5_69e0be192d9f4c36ab945b03835a7f9b_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Flux Form Regular', 'Trắng,Be,Đen', 'S,M,L,XL,XXL', 329000::numeric, 296100::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-flux-form-regular03_5419878ba64f46748a6fb02be758765a_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-flux-form-regular03_5419878ba64f46748a6fb02be758765a_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-flux-form-regular00_532afce3c5414332ae3bf46576330f6d_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-flux-form-regular06_218168a634d046e3ac82d6252e9de8de_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jogger Nam Calm Form Regular', 'Be Nhạt,Be Đậm,Xám Rêu,Xanh Đen', '29,30,31,32,33,34,36', 479000::numeric, 431100::numeric, 16, 'https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-calm-form-regular88_479b328fe37c4e3b8123e9db6f2696f8_large.jpg', '{"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-calm-form-regular88_479b328fe37c4e3b8123e9db6f2696f8_large.jpg"],"Be Đậm":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-calm-form-regular91_8e4e96142e7b4a67ab3c44f2692ffdbd_large.jpg"],"Xám Rêu":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-calm-form-regular25_4e17ff5f9d374b14ab620b7f18a0b6b5_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-calm-form-regular92_a6b1100c45054e73b1e2cddf41b16400_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Kaki Nam Settle Form Regular', 'Nâu Nhạt,Be,Nâu,Đen', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-settle-form-regular__5__9c28b4a9104942a99d188176c7d820f9_large.jpg', '{"Nâu Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-settle-form-regular__5__9c28b4a9104942a99d188176c7d820f9_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-settle-form-regular__3__90c5bb6e5b53498d83006ef3cb90d58e_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-settle-form-regular__6__ec040ceb4abf400faaa5121141fba0e1_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-settle-form-regular__2__5000ca699d6e40c5b8739feba78b0461_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Bomber Nam Allstar Form Regular', 'Đen', 'S,M,L,XL,XXL', 699000::numeric, 629100::numeric, 49, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-bomber-nam-allstar-form-regular48_36b390122a2041f487707c416f176e8e_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-bomber-nam-allstar-form-regular48_36b390122a2041f487707c416f176e8e_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Mono Form Regular', 'Be', 'S,M,L,XL,XXL', 429000::numeric, 349000::numeric, 19, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-mono-form-regular1_68672fac00f54e2e8d0618bc86dbc817_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-mono-form-regular1_68672fac00f54e2e8d0618bc86dbc817_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cosmic Draft Form Boxy', 'Trắng', 'S,M,L,XL,XXL', 349000::numeric, 279000::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cosmic-draft-form-boxy-1_03f099ed2e954f7c8428e63015059620_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-cosmic-draft-form-boxy-1_03f099ed2e954f7c8428e63015059620_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Nón Lưỡi Trai Nam Passion', 'Trắng Kem', 'Freesize', 279000::numeric, 251100::numeric, 38, 'https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-passion-1_cf8073dd9d044168a957e72597988e4c_large.jpg', '{"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/non-luoi-trai-nam-passion-1_cf8073dd9d044168a957e72597988e4c_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Simple Form Slim Straight', 'Đen,Trắng,Nâu', '29,30,31,32,33,34,36', 529000::numeric, 476100::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-simple-form-slim-straight68_cf645f3482434f73ac8bda1e6a76a7b5_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-simple-form-slim-straight68_cf645f3482434f73ac8bda1e6a76a7b5_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-simple-form-slim-straight65_5a83724b6a564a2c94068bf59a3e89a1_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-simple-form-slim-straight63_2214837e91574c188cf190765617e530_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Frontier Form Loose', 'Xám Nhạt Wash', '29,30,31,32,33,34,36', 429000::numeric, 386100::numeric, 20, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-frontier-form-loose__7__219c0d456e914a68b38cc4ab1d2ca270_large.jpg', '{"Xám Nhạt Wash":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-frontier-form-loose__7__219c0d456e914a68b38cc4ab1d2ca270_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Kaki Nam Scisp Form Regular', 'Be Đậm,Trắng,Đen,Xanh,Nâu,Be Nhạt', '29,30,31,32,33,34,36', 349000::numeric, 314100::numeric, 18, 'https://cdn.hstatic.net/products/1000360022/img_1831_1e8a80672b334200b37aa89aff8c2a87_large.jpg', '{"Be Đậm":["https://cdn.hstatic.net/products/1000360022/img_1831_1e8a80672b334200b37aa89aff8c2a87_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-scisp-form-regular33_3f76d596ab3c4be9ad5b7bf7e1735364_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-scisp-form-regular32_0c0152a9bd334902bc59ca752c003bfd_large.jpg"],"Xanh":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-scisp-form-regular37_401b34e87ef642659ffe2a611ef5ab8c_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-scisp-form-regular35_95b688906aa047c5837ad6386ebe3d4a_large.jpg"],"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-short-kaki-nam-scisp-form-regular38_f7644a315cc04c65b1ec566873e9821f_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Arch Form Regular', 'Nâu,Xanh,Xám,Đen,Trắng', 'S,M,L,XL,XXL', 329000::numeric, 279000::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-arch-form-regular-4_ebc6f1df5c744d9a808635f5f9b2d68c_large.jpg', '{"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-arch-form-regular-4_ebc6f1df5c744d9a808635f5f9b2d68c_large.jpg"],"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-arch-form-regular-5_a84d21db494a4bcab23f5909ece855eb_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-arch-form-regular-2_0f0b0969149b4a3cba09b6bc5d3caa27_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-arch-form-regular-1_92554424e6c24db8a5034dff316bff40_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-arch-form-regular-3_611ff57c9b2845e6921f150d542a65a9_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Zephyr Form Regular', 'Xám Đậm,Xanh Đậm,Xanh Nhạt,Hồng Nhạt', '29,30,31,32,33,34,36', 249000::numeric, 149000::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-zephyr-form-regular-2_c0b5a3b661314d3bb7900999a862c5e7_large.jpg', '{"Xám Đậm":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-zephyr-form-regular-2_c0b5a3b661314d3bb7900999a862c5e7_large.jpg"],"Xanh Đậm":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-zephyr-form-regular_a4dee8b6efa94a648a0e0b645d476fac_large.jpg"],"Xanh Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-zephyr-form-regular-1_cc1b28ebf3a94ca48ca7a77135f8b257_large.jpg"],"Hồng Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-zephyr-form-regular-3_c5294f5e6ff541419ef6e8cda385fc08_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Seminal Form Boxy', 'Xanh Dương', 'S,M,L,XL,XXL', 349000::numeric, 149000::numeric, 30, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-seminal-form-boxy1_912c999361a54dbe98f655d5aaf4a637_large.jpg', '{"Xanh Dương":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-seminal-form-boxy1_912c999361a54dbe98f655d5aaf4a637_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Parallel Form Regular', 'Đen,Trắng,Be', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-parallel-form-regular__8__629968b8f698411f824064abd49c2828_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-parallel-form-regular__8__629968b8f698411f824064abd49c2828_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-parallel-form-regular__9__878989da16d7462a97f793ed98150b90_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-parallel-form-regular__6__297df4cbd47c424e862e7ab577aca2d8_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam New Rules Form Regular', 'Be Nhạt', 'S,M,L,XL,XXL', 379000::numeric, 279000::numeric, 23, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-new-rules-form-regular-1_f83a60a45cf04b22967ddf0ecf7d7f49_large.jpg', '{"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-new-rules-form-regular-1_f83a60a45cf04b22967ddf0ecf7d7f49_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Warp Knit Form Slim', 'Sọc Xanh,Sọc Xám', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 22, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-warp-knit-form-slim56_eb2ae453aed4419e95c620bc68a348c9_large.jpg', '{"Sọc Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-warp-knit-form-slim56_eb2ae453aed4419e95c620bc68a348c9_large.jpg"],"Sọc Xám":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-warp-knit-form-slim52_a6228a1e044a46e9856619caeb2c3e06_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Velocity Form Boxy', 'Đỏ,Xanh,Xám', 'S,M,L,XL,XXL', 349000::numeric, 149000::numeric, 40, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-velocity-form-boxy-7_282cd53fe33347edb3ef22f9b30f3bf0_large.jpg', '{"Đỏ":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-velocity-form-boxy-7_282cd53fe33347edb3ef22f9b30f3bf0_large.jpg"],"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-velocity-form-boxy-6_206921343919419d8557cecae11e927b_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-velocity-form-boxy-1_e82a35140ef2499c8a6a7e640d3c2a89_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Huddle Form Boxy', 'Đen', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 42, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-huddle-form-boxy-2_2b3c5dca00f349db8079215d8d06a07b_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-huddle-form-boxy-2_2b3c5dca00f349db8079215d8d06a07b_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Loud Dreams Form Regular', 'Đen,Trắng Kem', 'S,M,L,XL,XXL', 329000::numeric, 149000::numeric, 26, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-loud-dreams-form-regular-2_3668887fe4d94f8b8da7561169a05861_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-loud-dreams-form-regular-2_3668887fe4d94f8b8da7561169a05861_large.jpg"],"Trắng Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-loud-dreams-form-regular-3_67284082d8154ac0830771cb28d6821f_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Sandstorm Form Relaxed', 'Họa Tiết Sọc', 'S,M,L,XL,XXL', 349000::numeric, 249000::numeric, 22, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-sandstorm-form-relaxed-1_6765198ae2194fb082c936291f4fb760_large.jpg', '{"Họa Tiết Sọc":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-sandstorm-form-relaxed-1_6765198ae2194fb082c936291f4fb760_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jogger Nam Roadman Form Regular', 'Be Đậm,Be Nhạt,Đen', '29,30,31,32,33,34,36', 499000::numeric, 399000::numeric, 24, 'https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-roadman-form-regular95_0160173610ad4cbabc091816c6be0e49_large.jpg', '{"Be Đậm":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-roadman-form-regular95_0160173610ad4cbabc091816c6be0e49_large.jpg"],"Be Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-roadman-form-regular93_b687eb080aff428b95714af30ab7ae51_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-jogger-nam-roadman-form-regular97_19c1da029acc4bd0b9b91d09a8fecfaf_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Daily Breeze Form Trunks', 'Đen,Xám Be', '29,30,31,32,33,34,36', 119000::numeric, 107100::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-daily-breeze-form-trunks3_8da3b097e668498dbfaece378eb9f589_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-daily-breeze-form-trunks3_8da3b097e668498dbfaece378eb9f589_large.jpg"],"Xám Be":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-daily-breeze-form-trunks1_5f193a46ab9c4ca6b46c981b1062122c_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Refined Form Boxy', 'Trắng', 'S,M,L,XL,XXL', 399000::numeric, 329000::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-refined-form-boxy-1_dd5534a09f4c465892758c93183dbcc0_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-refined-form-boxy-1_dd5534a09f4c465892758c93183dbcc0_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Rawmute Form Regular', 'Đen,Trắng', 'S,M,L,XL,XXL', 299000::numeric, 249000::numeric, 23, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-rawmute-form-regular-1_95fa44bee17c46bab6ce5b58c1f8125c_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-rawmute-form-regular-1_95fa44bee17c46bab6ce5b58c1f8125c_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-rawmute-form-regular-5_823343182eda404e8c3f7f12a346d61c_large.jpg"]}'::jsonb),
        ('Set đồ', 'Set Đồ Ngắn Nam Edgestitch', 'Áo Polo Đen,Quần Short Đen', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 33, 'https://cdn.hstatic.net/products/1000360022/set-do-ngan-nam-edgestitch-2_c0ab9c7ff7a44c14838b3d542851ce1f_large.jpg', '{"Áo Polo Đen":["https://cdn.hstatic.net/products/1000360022/set-do-ngan-nam-edgestitch-2_c0ab9c7ff7a44c14838b3d542851ce1f_large.jpg"],"Quần Short Đen":["https://cdn.hstatic.net/products/1000360022/set-do-ngan-nam-edgestitch-4_67f7dc4cd4d349c28de29dabe5d9c8d7_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Puro Form Slim', 'Trắng,Đen,Be,Nâu', 'S,M,L,XL,XXL', 449000::numeric, 404100::numeric, 16, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-puro-form-slim884_b32111f60bce4afba4f504c6e7e0db70_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-puro-form-slim884_b32111f60bce4afba4f504c6e7e0db70_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-puro-form-slim888_9b3ca368dcb842a3b4d31d2073a40c1f_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-puro-form-slim879_7f236bdee1b34ee5b4fdecedd4ffda69_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-puro-form-slim890_97d2470c679b492cbf690534fe24fbe2_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Elite Mark Form Regular', 'Đen', 'S,M,L,XL,XXL', 429000::numeric, 349000::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-elite-mark-form-regular-1_9e8b9d90400d44aba336a88d70240fb1_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-elite-mark-form-regular-1_9e8b9d90400d44aba336a88d70240fb1_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Varxen Form Straight', 'Nâu,Be,Đen', '29,30,31,32,33,34,36', 499000::numeric, 399000::numeric, 40, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-varxen-form-straight__3__75d3c0aafbd24db9a5ff9ae33282aa4b_large.jpg', '{"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-varxen-form-straight__3__75d3c0aafbd24db9a5ff9ae33282aa4b_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-varxen-form-straight__2__61358bb78d974a3e812998e81cc924b3_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-varxen-form-straight__5__d93e25f6f72c4fb8b93c00b1e12b6f14_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Insignia ID Form Boxy', 'Đen Wash', 'S,M,L,XL,XXL', 329000::numeric, 249000::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-insignia-id-form-oversize-1_e0c66cdf784140babe9cd04065bcec50_large.jpg', '{"Đen Wash":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-insignia-id-form-oversize-1_e0c66cdf784140babe9cd04065bcec50_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Seraphin Form Regular', 'Xám Nhạt,Đen,Nâu,Xanh Navy', '29,30,31,32,33,34,36', 349000::numeric, 299000::numeric, 45, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-seraphin-form-regular-1_883f1cf937294c1290e673c75db0b914_large.jpg', '{"Xám Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-seraphin-form-regular-1_883f1cf937294c1290e673c75db0b914_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-seraphin-form-regular-2_22078a669d4c4f4c923cc4ecb323abdf_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-seraphin-form-regular-3_a6e097bc079c4f9eb1bd00ec4caab1a1_large.jpg"],"Xanh Navy":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-seraphin-form-regular_2c8048a3d98e40509905b48884b5dcb2_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Campus League Form Boxy', 'Sọc Xanh,Sọc Nâu', 'S,M,L,XL,XXL', 349000::numeric, 314100::numeric, 22, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-campus-league-form-boxy-2_1c551d939fe649d28bbf4080b3ee3e1a_large.jpg', '{"Sọc Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-campus-league-form-boxy-2_1c551d939fe649d28bbf4080b3ee3e1a_large.jpg"],"Sọc Nâu":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-campus-league-form-boxy-1_8792405476ff446a820237739794003a_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Urban Stripe Form Relaxed', 'Sọc Xanh,Sọc Xám', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 22, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-urban-stripe-form-relaxed_0043_73d4adde7e604332ba70c21087ee834f_large.jpg', '{"Sọc Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-urban-stripe-form-relaxed_0043_73d4adde7e604332ba70c21087ee834f_large.jpg"],"Sọc Xám":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-dai-urban-stripe-form-relaxed_0044_dff5895862c546e2b207f5fee6a518c5_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Axis Wide Form Loose', 'Đen,Xám', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 31, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-axis-wide-form-loose_9955_82e143a2cd6c4caab81be8afd382b993_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-axis-wide-form-loose_9955_82e143a2cd6c4caab81be8afd382b993_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-axis-wide-form-loose3_ada01d1664544d7abe10532f58985c6c_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam City Straight Form Straight', 'Đen,Xám,Be Nâu', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 37, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-city-straight-form-straight-1_d85bf46f1dac4019b575f0943a6efc99_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-city-straight-form-straight-1_d85bf46f1dac4019b575f0943a6efc99_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-city-straight-form-straight-2_f2bb796c72ef4515b48299d642001504_large.jpg"],"Be Nâu":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-city-straight-form-straight-4_0817caff554a4c1481b25781b19fe899_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Workday Ease Form Relaxed', 'Trắng,Xanh,Xanh Đen,Be', 'S,M,L,XL,XXL', 399000::numeric, 359100::numeric, 20, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-workday-ease-form-relaxed-3_fe80e62ab75a4c3ea248287beb0b2bd9_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-workday-ease-form-relaxed-3_fe80e62ab75a4c3ea248287beb0b2bd9_large.jpg"],"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-workday-ease-form-relaxed-2_6b6c326bdeb54d3990a190dfbce98c1a_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-workday-ease-form-relaxed-5_f48ae6682c7d4f8bbe4122fe3a53b4e6_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-workday-ease-form-relaxed-4_cb5f37b6784248e1bb16e55c5970f051_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Jeans Nam Skyfold Form Regular', 'Xanh Nhạt', 'S,M,L,XL,XXL', 699000::numeric, 499000::numeric, 22, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-jeans-nam-skyfold-form-regular-1_d25c9f1001e94d2090abbdd63f0df6cd_large.jpg', '{"Xanh Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-khoac-jeans-nam-skyfold-form-regular-1_d25c9f1001e94d2090abbdd63f0df6cd_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Sandfold Form Loose', 'Vàng Nâu,Đen,Be', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-sandfold-form-loose-2_b36fe3d824c14ba191cfea5157288cbf_large.jpg', '{"Vàng Nâu":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-sandfold-form-loose-2_b36fe3d824c14ba191cfea5157288cbf_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-sandfold-form-loose-1_27dfd4990e5f425fa010f2b5dc139f57_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-sandfold-form-loose_19e2e88ee4e140c39970577efa97b6fb_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Elevyn Form Boxy', 'Đỏ,Đen,Kem', 'S,M,L,XL,XXL', 349000::numeric, 99000::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-elevyn-form-boxy54_71112c8e05ca4efa87c22b2dad5ac0c7_large.jpg', '{"Đỏ":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-elevyn-form-boxy54_71112c8e05ca4efa87c22b2dad5ac0c7_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-elevyn-form-boxy63_dc4b044b23cc4991aced2f53de7b5da8_large.jpg"],"Kem":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-elevyn-form-boxy66_a2212278c20f4e71b48fbd3550e932c6_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Astra Form Boxy', 'Tím Phối Be', 'S,M,L,XL,XXL', 249000::numeric, NULL::numeric, 14, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-astra-form-boxy-2_f9dae89b30a942448a4b874b836b73dc_large.jpg', '{"Tím Phối Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-astra-form-boxy-2_f9dae89b30a942448a4b874b836b73dc_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Ống Suông Elevyn Form Straight', 'Xanh Wash', '29,30,31,32,33,34,36', 599000::numeric, 399000::numeric, 49, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-ong-suong-elevyn-form-straight_7846_c4f28f0ba87844fdb62296a149d2e20a_large.jpg', '{"Xanh Wash":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-ong-suong-elevyn-form-straight_7846_c4f28f0ba87844fdb62296a149d2e20a_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Combo 3 Vớ Nam No-Show Twinline', 'Trắng Xanh Đen', 'Freesize', 99000::numeric, 79000::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/combo-3-vo-nam-no-show-twinline_35aa0cf0b8d74177b060b76eb69c4518_large.jpg', '{"Trắng Xanh Đen":["https://cdn.hstatic.net/products/1000360022/combo-3-vo-nam-no-show-twinline_35aa0cf0b8d74177b060b76eb69c4518_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Cuban Sandstone Dye Form Relaxed', 'Họa Tiết', 'S,M,L,XL,XXL', 349000::numeric, 99000::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-cuban-sandstone-dye-form-relaxed_7566_de4e2ff93d074202be2418dc5b03f5ae_large.jpg', '{"Họa Tiết":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-cuban-sandstone-dye-form-relaxed_7566_de4e2ff93d074202be2418dc5b03f5ae_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Focus Form Boxy', 'Nâu', 'S,M,L,XL,XXL', 329000::numeric, 149000::numeric, 45, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-focus-form-boxy-1_01d76c997ed346f296503448be3207f0_large.jpg', '{"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-focus-form-boxy-1_01d76c997ed346f296503448be3207f0_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Vintage Brown Form Straight', 'Nâu Wash', '29,30,31,32,33,34,36', 549000::numeric, 399000::numeric, 15, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-vintage-brown-form-straight_7dd6736c8dba4d62985500043596e9c4_large.jpg', '{"Nâu Wash":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-vintage-brown-form-straight_7dd6736c8dba4d62985500043596e9c4_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Quarter Zip Form Regular', 'Đen,Be,Trắng', 'S,M,L,XL,XXL', 379000::numeric, 341100::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-quarter-zip-form-regular_7843_6118a222b588448bab2d577cfc4be983_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-quarter-zip-form-regular_7843_6118a222b588448bab2d577cfc4be983_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-quarter-zip-form-regular_7839_096076ce023a46c69abbb4e4f1edaef5_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-quarter-zip-form-regular1_ef9a11d53cc5479a9cc1f397a98e1327_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Fadegrain Form Regular', 'Rêu', 'S,M,L,XL,XXL', 349000::numeric, 149000::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-fadegrain-form-regular_4781_d5f385c08c7148df977a1dc4acbee50a_large.jpg', '{"Rêu":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-fadegrain-form-regular_4781_d5f385c08c7148df977a1dc4acbee50a_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Speckled Form Loose', 'Xám,Kem,Nâu', '29,30,31,32,33,34,36', 329000::numeric, 249000::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-speckled-form-loose-2_e225dc825f9741899dc058580bf0e7b5_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-speckled-form-loose-2_e225dc825f9741899dc058580bf0e7b5_large.jpg"],"Kem":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-speckled-form-loose-1_0bea5122ef024394892d79cb22252919_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-speckled-form-loose_b897254723f04d219b54984eaf685546_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Sweatshirt Nam In Dallas Form Loose', 'Xám Merlange', 'S,M,L,XL,XXL', 199000::numeric, NULL::numeric, 48, 'https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-nam-in-dallas-form-loose_9867_d4ff5d73ab40441580066086b8dd3083_large.jpg', '{"Xám Merlange":["https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-nam-in-dallas-form-loose_9867_d4ff5d73ab40441580066086b8dd3083_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Ống Suông Scar Form Straight', 'Xám Đen Wash,Xanh Wash', '29,30,31,32,33,34,36', 579000::numeric, 399000::numeric, 19, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-ong-suong-scar-form-straight-1_6427_3e9cbf1ad29c4751854ea1d5cd953140_large.jpg', '{"Xám Đen Wash":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-ong-suong-scar-form-straight-1_6427_3e9cbf1ad29c4751854ea1d5cd953140_large.jpg"],"Xanh Wash":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-ong-suong-scar-form-straight_6184_ce99a1a822244bf7a94ee78ceaa8159f_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn AM Daylight Form Relaxed', 'Xanh,Trắng', 'S,M,L,XL,XXL', 379000::numeric, 299000::numeric, 45, 'https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-am-daylight-form-relaxed-2_b458504a00134b12b902677a942c1ce3_large.jpg', '{"Xanh":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-am-daylight-form-relaxed-2_b458504a00134b12b902677a942c1ce3_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-so-mi-nam-tay-ngan-am-daylight-form-relaxed-1_c51405fd70b6482da7c8a067a82325a2_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Tay Dài Disney Race League Form Regular', 'Trắng', 'S,M,L,XL,XXL', 429000::numeric, 299000::numeric, 25, 'https://cdn.hstatic.net/products/1000360022/set-do-nam-ngan-orgnls-form-regular6520_d3b91ebf0f714be89fb60cb83ae6d982_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/set-do-nam-ngan-orgnls-form-regular6520_d3b91ebf0f714be89fb60cb83ae6d982_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Skyfold Form Straight', 'Sọc Xanh', '29,30,31,32,33,34,36', 599000::numeric, 499000::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-skyfold-form-straight_5126_f9b398ac3d9547e8806f6451a6ab0c0b_large.jpg', '{"Sọc Xanh":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-skyfold-form-straight_5126_f9b398ac3d9547e8806f6451a6ab0c0b_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Túi Đeo Chéo Nam Da One Unit', 'Đen', 'Freesize', 549000::numeric, 494100::numeric, 16, 'https://cdn.hstatic.net/products/1000360022/thi_t_k__ch_a_c__t_n__3__8a04e0fc87a94a65b8c1a65e407cfa54_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/thi_t_k__ch_a_c__t_n__3__8a04e0fc87a94a65b8c1a65e407cfa54_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Velocity Form Regular', 'Đen', 'S,M,L,XL,XXL', 249000::numeric, NULL::numeric, 41, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-velocity-double-face-cvc-form-regular_0388_9e5c6cbab3714682b61c5fc57a248c45_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-velocity-double-face-cvc-form-regular_0388_9e5c6cbab3714682b61c5fc57a248c45_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Minimal Luxe Form Regular', 'Xám,Be,Đen', '29,30,31,32,33,34,36', 349000::numeric, 249000::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-minimal-luxe-form-regular-2_fa1ffce228f040fc8079a2c53a4acf63_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-minimal-luxe-form-regular-2_fa1ffce228f040fc8079a2c53a4acf63_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-minimal-luxe-form-regular_c7fcd74acdeb485182259687816eedad_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-minimal-luxe-form-regular-1_0f55bd47367e4f6481fd7f72f737f9e7_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Jeans Nam Gridline Form Loose', 'Xanh Đậm', '29,30,31,32,33,34,36', 399000::numeric, 299000::numeric, 44, 'https://cdn.hstatic.net/products/1000360022/quan-short-jeans-nam-gridline-form-loose-1_aa526516525b4e95a8670ce50603bdd0_large.jpg', '{"Xanh Đậm":["https://cdn.hstatic.net/products/1000360022/quan-short-jeans-nam-gridline-form-loose-1_aa526516525b4e95a8670ce50603bdd0_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jogger Cargo Nam Military Form Straight', 'Be,Xám', '29,30,31,32,33,34,36', 579000::numeric, 449000::numeric, 50, 'https://cdn.hstatic.net/products/1000360022/quan-jogger-cargo-nam-military-form-straight-2_27620ed136a14806863825d22bfd894b_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/quan-jogger-cargo-nam-military-form-straight-2_27620ed136a14806863825d22bfd894b_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-jogger-cargo-nam-military-form-straight_08155e7a0e444e28895f5efa11d88f85_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Base Layer', 'Đen,Xám Xanh', '29,30,31,32,33,34,36', 119000::numeric, 99000::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-base-layer_6549_61f6b3e47584475e9efe9d292f18555d_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-base-layer_6549_61f6b3e47584475e9efe9d292f18555d_large.jpg"],"Xám Xanh":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-base-layer_6546_e6c309cf84c847e5b94e655ec199cc0f_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Dryflex', 'Xanh Đen,Xám Đậm,Đen', '29,30,31,32,33,34,36', 119000::numeric, 99000::numeric, 42, 'https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-dryflex73_29472b082b0c417e8765ba460085f580_large.jpg', '{"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-dryflex73_29472b082b0c417e8765ba460085f580_large.jpg"],"Xám Đậm":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-dryflex68_369320de4cdf4ea4a4f3a3b5195b2402_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-dryflex64_f1a54fb9214548c399374c92ad001c41_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Zenith Form Slimfit', 'Trắng,Đen,Be', '29,30,31,32,33,34,36', 429000::numeric, 349000::numeric, 15, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-zenith-form-slimfit-1_1e5eb51685314a6cb5fc2ceca89f11e7_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-zenith-form-slimfit-1_1e5eb51685314a6cb5fc2ceca89f11e7_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-zenith-form-slimfit-6_3a7db4dfe15f49a7a268db2f7833bcc3_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-zenith-form-slimfit-7_1b44d558393c42c88804b14b8145de67_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Túi Đeo Chéo Nam Da Saffiano', 'Đen,Be', 'Freesize', 699000::numeric, 629100::numeric, 29, 'https://cdn.hstatic.net/products/1000360022/tui-deo-cheo-nam-da-saffiano-1_e8f75140b59d4a03be46dd6e373d0955_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/tui-deo-cheo-nam-da-saffiano-1_e8f75140b59d4a03be46dd6e373d0955_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/tui-deo-cheo-nam-da-saffiano_b86182a9fcf44705947cd94cb62cf6a3_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Nineteen Egde Form Boxy', 'Đen', 'S,M,L,XL,XXL', 349000::numeric, 249000::numeric, 19, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-nineteen-egde-form-boxy_4550_8008f26277e54321aef95e2ead008e80_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-nineteen-egde-form-boxy_4550_8008f26277e54321aef95e2ead008e80_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Dune Form Straight', 'Nâu Wash', '29,30,31,32,33,34,36', 599000::numeric, 399000::numeric, 36, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-dune-form-straight_5213_7057f150e3c54e4ba116435450580896_large.jpg', '{"Nâu Wash":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-dune-form-straight_5213_7057f150e3c54e4ba116435450580896_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Iconic Form Regular', 'Be,Xanh Dương,Đen', 'S,M,L,XL,XXL', 99000::numeric, NULL::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/ao-thun-nam-cotton-iconic-form-regular_0128_bcb67629ca41460e84f685a7fc6d83a9_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-cotton-iconic-form-regular_0128_bcb67629ca41460e84f685a7fc6d83a9_large.jpg"],"Xanh Dương":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-cotton-iconic-form-regular_0135_bcec677074d243708155aba54b92be83_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-thun-nam-cotton-iconic-form-regular_0134_ec53a35e395b4ab6bf1f14569a1c73f2_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Aero', 'Đen,Xám Đậm,Xanh Đen,Xám Nhạt', '29,30,31,32,33,34,36', 120000::numeric, 99000::numeric, 11, 'https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-aero75_60582f2db08d46478052b9d61f07f303_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-aero75_60582f2db08d46478052b9d61f07f303_large.jpg"],"Xám Đậm":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-aero66_cfc8f2611fbd4bc1b078c7c0d4e917b3_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-aero80_3f0abb4e8a6c4041bdd90c257ef95cb5_large.jpg"],"Xám Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-aero83_a8894c4c31bb4933ae95deedfe951ff7_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Airflex Siêu Gọn Nhẹ Grey Form Regular', 'Grey', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 10, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-airflex-sieu-gon-nhe-grey-form-regular_5330_92a84d519d154b9d9074f55f1afd8320_large.jpg', '{"Grey":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-airflex-sieu-gon-nhe-grey-form-regular_5330_92a84d519d154b9d9074f55f1afd8320_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Airflex Siêu Gọn Nhẹ Black Form Regular', 'Black', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 49, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-airflex-black-form-regular28_b69f578bb9a544949a3da794ed4dae90_large.jpg', '{"Black":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-airflex-black-form-regular28_b69f578bb9a544949a3da794ed4dae90_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Airflex Siêu Gọn Nhẹ Performance Form Slim', 'Be Đậm,Be,Đen,Xanh Đen', '29,30,31,32,33,34,36', 499000::numeric, 399000::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-airflex-sieu-gon-nhe-performance-form-slim_0230_8f05167e91eb433bba280ad4388643da_large.jpg', '{"Be Đậm":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-airflex-sieu-gon-nhe-performance-form-slim_0230_8f05167e91eb433bba280ad4388643da_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-airflex-sieu-gon-nhe-performance-form-slim_0234_2444d79edfaa421e864b2b04fb2379fe_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-airlfex-mau-den_9f1809b86e51479aa324d923df748ffa_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-airflex-sieu-gon-nhe-performance-form-slim_0227_69d19d34691d405eaa48a349d01f239d_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Tây Nam Airflex Siêu Gọn Nhẹ Multi-Task Form Slim', 'Đen,Xám,Nâu', '29,30,31,32,33,34,36', 429000::numeric, 299000::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/quan-short-tay-nam-airflex-sieu-gon-nhe-multi-task-form-slim9991_f177f46115cd4673b7b447f59ebe9a3e_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-tay-nam-airflex-sieu-gon-nhe-multi-task-form-slim9991_f177f46115cd4673b7b447f59ebe9a3e_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-tay-nam-airflex-sieu-gon-nhe-multi-task-form-slim9993_3b193b50bf714de1aada22c54dcdc7d6_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-short-tay-nam-airflex-sieu-gon-nhe-multi-task-form-slim9992_b5b600273e6c404882017461b57b279f_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Twin Stripe Form Regular', 'Đen', 'S,M,L,XL,XXL', 349000::numeric, 249000::numeric, 24, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-twin-stripe-form-regular_9668_a443b84da72e4101af62d0bfba8335c9_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-twin-stripe-form-regular_9668_a443b84da72e4101af62d0bfba8335c9_large.jpg"]}'::jsonb),
        ('Set đồ', 'Set Đồ Nỉ Nam Distance', 'Áo Nỉ Đen,Áo Nỉ Kem,Áo Nỉ Nâu,Quần Dài Đen,Quần Dài Kem,Quần Dài Nâu', 'S,M,L,XL,XXL', 249000::numeric, NULL::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/set-do-ni-nam-distance-form-loose0097_792b7502c39b463e9c20a6d568b47c21_large.jpg', '{"Áo Nỉ Đen":["https://cdn.hstatic.net/products/1000360022/set-do-ni-nam-distance-form-loose0097_792b7502c39b463e9c20a6d568b47c21_large.jpg"],"Áo Nỉ Kem":["https://cdn.hstatic.net/products/1000360022/set-do-ni-nam-distance-form-loose0109_0e30f0835d2e4ee6a9c3d9e7373b8dee_large.jpg"],"Áo Nỉ Nâu":["https://cdn.hstatic.net/products/1000360022/set-do-ni-nam-distance-form-loose0102_9bf3fcaea1f74d339332339b3d7c9bfa_large.jpg"],"Quần Dài Đen":["https://cdn.hstatic.net/products/1000360022/set-do-ni-nam-distance-form-loose0115_ee2c872a938e47f58432f6be653fecce_large.jpg"],"Quần Dài Kem":["https://cdn.hstatic.net/products/1000360022/set-do-ni-nam-distance-form-loose0117_731fed4983b842e28bd50b4214ceef15_large.jpg"],"Quần Dài Nâu":["https://cdn.hstatic.net/products/1000360022/set-do-ni-nam-distance-form-loose_0113_06fd555e43704280b6b5a23b6778a1aa_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Sweatshirt Nỉ Nam Dynamic Form Loose', 'Xám', 'S,M,L,XL,XXL', 499000::numeric, 249000::numeric, 23, 'https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-ni-nam-dynamic-form-loose_9902_da0dbfd52c07434f9a9da6b2a70b4cd1_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-ni-nam-dynamic-form-loose_9902_da0dbfd52c07434f9a9da6b2a70b4cd1_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Classic City Form Regular', 'Đen,Be', 'S,M,L,XL,XXL', 379000::numeric, 279000::numeric, 9, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-classic-city-ca-map-2c-cvc-form-regular_0400_7318ca1ae1ea4f2b8632e14f8cbc3d2f_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-classic-city-ca-map-2c-cvc-form-regular_0400_7318ca1ae1ea4f2b8632e14f8cbc3d2f_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-classic-city-ca-map-2c-cvc-form-regular_0396_60b56be6f914465d952280745977e341_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam ICDN Orgnls United Form Regular', 'Đen', 'S,M,L,XL,XXL', 399000::numeric, 299000::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-icdn-orgnls-united-form-regular_9460_41487dc8e55745a7b269fcbedd25321c_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-icdn-orgnls-united-form-regular_9460_41487dc8e55745a7b269fcbedd25321c_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Jeans Nam Monogram Form Regular', 'Xanh,Xanh Nhạt', '29,30,31,32,33,34,36', 379000::numeric, 249000::numeric, 27, 'https://cdn.hstatic.net/products/1000360022/quan-short-icondenim-monogram-2_c6e016460dba4282a7f8dd27c3f26e3e_large.jpg', '{"Xanh":["https://cdn.hstatic.net/products/1000360022/quan-short-icondenim-monogram-2_c6e016460dba4282a7f8dd27c3f26e3e_large.jpg"],"Xanh Nhạt":["https://cdn.hstatic.net/products/1000360022/quan-short-icondenim-monogram-1_b7819da95b3640618a7bcb0d6e1c9abf_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Hoạ Tiết Jacquard Form Straight', 'Xanh Đậm', '29,30,31,32,33,34,36', 549000::numeric, 299000::numeric, 26, 'https://cdn.hstatic.net/products/1000360022/quan-jean-nam-hoa-tiet-jacquard-form-straight293_fde44f3aa0c641c29164d1a794446462_large.jpg', '{"Xanh Đậm":["https://cdn.hstatic.net/products/1000360022/quan-jean-nam-hoa-tiet-jacquard-form-straight293_fde44f3aa0c641c29164d1a794446462_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Essence Form Regular', 'Trắng,Đen,Be,Rêu,Vàng Đậm', 'S,M,L,XL,XXL', 349000::numeric, 279000::numeric, 33, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-double-face-cvc-essence-form-regular1195_7e3f2a3b176f4c068a998323117869ad_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-double-face-cvc-essence-form-regular1195_7e3f2a3b176f4c068a998323117869ad_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-double-face-cvc-essence-form-regular1193_d89f9474c41b4682b5e45646a414060a_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-double-face-cvc-essence-form-regular1191_8f0bb55cf95c49449ae07844cb8ca122_large.jpg"],"Rêu":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-double-face-cvc-essence-form-regular1188_9606b7082dbb4f9cae1b547d9e5af52d_large.jpg"],"Vàng Đậm":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-double-face-cvc-essence-form-regular1197_f611817a6cde4864bfa4ee5034f1ede8_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Paints Form Straight', 'Light Blue', '29,30,31,32,33,34,36', 549000::numeric, 399000::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-paints-form-straight2905_a24a985ae5c042db82406196816bfec4_large.jpg', '{"Light Blue":["https://cdn.hstatic.net/products/1000360022/quan-jeans-nam-paints-form-straight2905_a24a985ae5c042db82406196816bfec4_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Phao Ghile Nam Conjugate Fiber 9D Form Regular', 'Be,Xanh Đen,Đen', 'S,M,L,XL,XXL', 549000::numeric, 299000::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-ghile-nam-conjugate-fiber-9d-form-regular90_1bbadfa135514ae7b88e94f3e1236b66_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-ghile-nam-conjugate-fiber-9d-form-regular90_1bbadfa135514ae7b88e94f3e1236b66_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-ghile-nam-conjugate-fiber-9d-form-regular93_f10b982183f84f1b8634ba362f655c33_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-ghile-nam-conjugate-fiber-9d-form-regular96_a6bee7e7647740bdbc1bf179f3e11e98_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Túi Nam Đeo Chéo Minimalist PU Multi-Pocket', 'Đen,Xanh Đen', 'Freesize', 699000::numeric, 399000::numeric, 11, 'https://cdn.hstatic.net/products/1000360022/img_6624_961e63f5d05d4db1bd64257fc04a87c4_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/img_6624_961e63f5d05d4db1bd64257fc04a87c4_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/tui-nam-deo-cheo-minimalist-pu-multi-pocket97_d680167a624b473b9a0dd41f1cebc681_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Sweatshirt Nam Varsity States Form Regular', 'Xanh Navy,Be,Đen', 'S,M,L,XL,XXL', 399000::numeric, 249000::numeric, 24, 'https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-nam-varsity-states-form-regular_5199_890fbc80227947579d2faf0d65ec4080_large.jpg', '{"Xanh Navy":["https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-nam-varsity-states-form-regular_5199_890fbc80227947579d2faf0d65ec4080_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-nam-varsity-states-form-regular_5196_3ef65101796b4f07b9f487d1d1595f2f_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-sweatshirt-nam-varsity-states-form-regular_5198_c4b1d9511ee542a8843008984d03ae59_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Monotype Form Regular', 'Tím,Be,Xám Rêu', 'S,M,L,XL,XXL', 399000::numeric, 149000::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/ao_so_mi_nam_tay_dai_monotype_form_regular21_0b677be476c14896a6422c5c107e24f9_large.jpg', '{"Tím":["https://cdn.hstatic.net/products/1000360022/ao_so_mi_nam_tay_dai_monotype_form_regular21_0b677be476c14896a6422c5c107e24f9_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao_so_mi_nam_tay_dai_monotype_form_regular19_509a49dc14df43c0915888a42c2be712_large.jpg"],"Xám Rêu":["https://cdn.hstatic.net/products/1000360022/ao_so_mi_nam_tay_dai_monotype_form_regular23_c6fdf59507264d59870a5ae3e83501e6_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Phao Nam ICON AirLite Puffer Jacket Form Regular', 'Be,Nâu,Đen,Xám Đậm,Xanh Nhạt', 'S,M,L,XL,XXL', 749000::numeric, 299000::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-icon-airlite-puffer-jacket-form-regular43_94e0b19c1d6444fd80e37c473a15aeed_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-icon-airlite-puffer-jacket-form-regular43_94e0b19c1d6444fd80e37c473a15aeed_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-icon-airlite-puffer-jacket-form-regular49_878bc8413ccc4c74b3aa226422e32541_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-icon-airlite-puffer-jacket-form-regular52_558159aab8094a05b3bd289079b988fe_large.jpg"],"Xám Đậm":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-icon-airlite-puffer-jacket-form-regular47_360435bd45db4e34b7a5c5be5de2e2ea_large.jpg"],"Xanh Nhạt":["https://cdn.hstatic.net/products/1000360022/ao-khoac-phao-nam-icon-airlite-puffer-jacket-form-regular46_ae8916573886452e94d58a32dadd4936_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Basic Logo Form Trunks', 'Đen,Xanh Đen,Trắng', '29,30,31,32,33,34,36', 120000::numeric, 79000::numeric, 36, 'https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-basic-logo-form-trunks36_a5e9e36a5a6243cfb3e869195ebfd69f_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-basic-logo-form-trunks36_a5e9e36a5a6243cfb3e869195ebfd69f_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-basic-logo-form-trunks29_782aaaea571448248e0690ba978e915c_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-boxer-nam-basic-logo-form-trunks38_b70fdd88dcaf4395bca6d8e523866bac_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jean Nam Siêu Nhẹ Dark Grey ICON105 Form Loose', 'Dark Grey', '29,30,31,32,33,34,36', 429000::numeric, 299000::numeric, 11, 'https://cdn.hstatic.net/products/1000360022/quan-jean-nam-sieu-nhe-ong-suong-dark-grey-icon105-form-straight09_55b78ec769f74be1862d95ca2d360f0e_large.jpg', '{"Dark Grey":["https://cdn.hstatic.net/products/1000360022/quan-jean-nam-sieu-nhe-ong-suong-dark-grey-icon105-form-straight09_55b78ec769f74be1862d95ca2d360f0e_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Dép Nam Easy Strap Slides', 'Be,Đen', '39,40,41,42,43', 449000::numeric, 199000::numeric, 40, 'https://cdn.hstatic.net/products/1000360022/img_6889_172cfb2987ce4f25a762e4ec45433ef9_large.jpg', '{"Be":["https://cdn.hstatic.net/products/1000360022/img_6889_172cfb2987ce4f25a762e4ec45433ef9_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/img_6886_1750dcd3cbf5466ba2d22b695e6ad20b_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Bomber Nam Freshman Varsity Form Regular', 'Xanh Lá,Xanh Navy', 'S,M,L,XL,XXL', 349000::numeric, NULL::numeric, 17, 'https://cdn.hstatic.net/products/1000360022/img_0186_81f0ec2bb5994b188124eaed78b40425_large.jpg', '{"Xanh Lá":["https://cdn.hstatic.net/products/1000360022/img_0186_81f0ec2bb5994b188124eaed78b40425_large.jpg"],"Xanh Navy":["https://cdn.hstatic.net/products/1000360022/ao-khoac-bomber-nam-freshman-varsity-form-regular_2014_bab0f8140e2e445f811a1063133a3510_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Nỉ Sweatshirt Nam Track Life Nỉ Form Regular', 'Xám Melange', 'S,M,L,XL,XXL', 379000::numeric, 249000::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/img_9854_617843939bf748c1b2b6a58a8e77cbd2_large.jpg', '{"Xám Melange":["https://cdn.hstatic.net/products/1000360022/img_9854_617843939bf748c1b2b6a58a8e77cbd2_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Seamless Knit', 'Trắng,Xám,Đen', '29,30,31,32,33,34,36', 100000::numeric, 79000::numeric, 48, 'https://cdn.hstatic.net/products/1000360022/img_8946_9f89ea160482443194cd26398ecb95c2_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/img_8946_9f89ea160482443194cd26398ecb95c2_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/img_8934_d7ce1aee599b4918bcb1fcd2170c9bda_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/img_8949_b1ba180474b748e7a8e7824d07097f6d_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Túi Đeo Chéo Nam Da Black Reign', 'Đen', 'Freesize', 629000::numeric, 449000::numeric, 39, 'https://cdn.hstatic.net/products/1000360022/tui-deo-cheo-nam-da-black-reign_6aa5ba0d5a4344e6a573a3bcf4905ff6_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/tui-deo-cheo-nam-da-black-reign_6aa5ba0d5a4344e6a573a3bcf4905ff6_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Monte Harrison Trousers Form Slim', 'Sọc Xám,Sọc Đen', '29,30,31,32,33,34,36', 479000::numeric, 299000::numeric, 28, 'https://cdn.hstatic.net/products/1000360022/img_7635_38c74ba530b948e9bebb1f381b890dcd_large.jpg', '{"Sọc Xám":["https://cdn.hstatic.net/products/1000360022/img_7635_38c74ba530b948e9bebb1f381b890dcd_large.jpg"],"Sọc Đen":["https://cdn.hstatic.net/products/1000360022/img_7637_c670043cd75e41e39649adb8f96e2635_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Jean Nam Dark Grey Form Regular', 'Dark Grey', '29,30,31,32,33,34,36', 350000::numeric, 199000::numeric, 41, 'https://cdn.hstatic.net/products/1000360022/img_6570_5fa34f0ac68c401abbc460c4baa10e1a_large.jpg', '{"Dark Grey":["https://cdn.hstatic.net/products/1000360022/img_6570_5fa34f0ac68c401abbc460c4baa10e1a_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Cargo Kaki Nam Washed Form Straight', 'Đen,Be,Nâu', '29,30,31,32,33,34,36', 549000::numeric, 349000::numeric, 47, 'https://cdn.hstatic.net/products/1000360022/quan-cargo-nam-washed-khaki-form-straight-3_d14f170a28af439693cec1dcaef18744_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-cargo-nam-washed-khaki-form-straight-3_d14f170a28af439693cec1dcaef18744_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/quan-cargo-nam-washed-khaki-form-straight_a26e75cdea514af981d0c0e6c285d435_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-cargo-nam-washed-khaki-form-straight-2_7fa0c638873a4a9d92fd6bd2da18639f_large.jpg"]}'::jsonb),
        ('Set đồ', 'Set Đồ Nam Orgnls Scuba Form Regular', 'Áo Thun Xám,Áo Thun Hồng,Áo Thun Đen,Quần Short Xám,Quần Short Hồng,Quần Short Đen', 'S,M,L,XL,XXL', 149000::numeric, NULL::numeric, 10, 'https://cdn.hstatic.net/products/1000360022/set-do-nam-orgnls-scuba-form-regular_0601_9aaed004029e4aebae10494ec06cfe1f_large.jpg', '{"Áo Thun Xám":["https://cdn.hstatic.net/products/1000360022/set-do-nam-orgnls-scuba-form-regular_0601_9aaed004029e4aebae10494ec06cfe1f_large.jpg"],"Áo Thun Hồng":["https://cdn.hstatic.net/products/1000360022/set-do-nam-orgnls-scuba-form-regular_0609_56192e33efee4cc7b33609b8173203f9_large.jpg"],"Áo Thun Đen":["https://cdn.hstatic.net/products/1000360022/set-do-nam-orgnls-scuba-form-regular_0604_21b9b43e5bfe4eab8a603d3a44ff180f_large.jpg"],"Quần Short Xám":["https://cdn.hstatic.net/products/1000360022/set-do-nam-orgnls-scuba-form-regular_0600_9659168b35164ed2bc2f135d9db9b41c_large.jpg"],"Quần Short Hồng":["https://cdn.hstatic.net/products/1000360022/set-do-nam-orgnls-scuba-form-regular_0606_91cc7e6f87fb4730a1dc8c644c92318e_large.jpg"],"Quần Short Đen":["https://cdn.hstatic.net/products/1000360022/set-do-nam-orgnls-scuba-form-regular_0603_0f72e400025a487881c13cd887952174_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Metallic ICDN Form Regular', 'Xanh,Đen,Be', '29,30,31,32,33,34,36', 379000::numeric, 99000::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/img_9694_3df02ba93e11463eb80d2bb38620b7ea_large.jpg', '{"Xanh":["https://cdn.hstatic.net/products/1000360022/img_9694_3df02ba93e11463eb80d2bb38620b7ea_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/img_9701_74ce2082b0b94242be7894e1e5d6a833_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/img_9699_911ef1c6094249ecafc00bdd3914a259_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Classic Fit Sideband Form Straight', 'Rêu,Kem,Đen', '29,30,31,32,33,34,36', 429000::numeric, 299000::numeric, 10, 'https://cdn.hstatic.net/products/1000360022/img_1811_cb7ee96aded94e52b811c4a76e5e8637_large.jpg', '{"Rêu":["https://cdn.hstatic.net/products/1000360022/img_1811_cb7ee96aded94e52b811c4a76e5e8637_large.jpg"],"Kem":["https://cdn.hstatic.net/products/1000360022/img_1809_26e1f430350048e4850ccb189d0f2191_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/img_1807_09d3b3f0293648d2ab3569e8f178d040_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Urban Trousers Form Slim Crop', 'Xám Đậm,Đen', '29,30,31,32,33,34,36', 429000::numeric, 299000::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/quan-tay-nam-urban-trousers-form-slim-crop-xam_d58acf97e1c940cbbb8c8a656c416709_large.jpg', '{"Xám Đậm":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-urban-trousers-form-slim-crop-xam_d58acf97e1c940cbbb8c8a656c416709_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-tay-nam-urban-trousers-form-slim-crop-den_1889ae9b5aa2492a94509dbff4035612_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Orgnls Raw Edge Shorts Form Loose', 'Light Blue,Mid Blue,Đen,Xám', '29,30,31,32,33,34,36', 429000::numeric, 299000::numeric, 49, 'https://cdn.hstatic.net/products/1000360022/quan-short-nam-orgnls-raw-edge-shorts-form-loose03_10d7b3494fbc438487973d01e947dd13_large.jpg', '{"Light Blue":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-orgnls-raw-edge-shorts-form-loose03_10d7b3494fbc438487973d01e947dd13_large.jpg"],"Mid Blue":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-orgnls-raw-edge-shorts-form-loose06_1729bea5ddcf4fa59ae520189402335b_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-orgnls-raw-edge-shorts-form-loose05_5988988b2c0241cf8e37398a0a40f8c9_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/quan-short-nam-orgnls-raw-edge-shorts-form-loose02_1c1efee6a41544979a76bc676875d198_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Active Camo Form Trunks', 'Trắng,Xanh Xám,Xanh Đen', '29,30,31,32,33,34,36', 120000::numeric, 79000::numeric, 36, 'https://cdn.hstatic.net/products/1000360022/img_4633_74dafdfc63464af4861fc47e482c8f45_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/img_4633_74dafdfc63464af4861fc47e482c8f45_large.jpg"],"Xanh Xám":["https://cdn.hstatic.net/products/1000360022/img_4623_573b27a9cdb0479bbb6dd001fbcff257_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/img_4628_770f68aafca84a568ea1e884c2a4d198_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Nam Active Logo Box Trunks', 'Đen,Xanh Dương,Xanh Lá', '29,30,31,32,33,34,36', 120000::numeric, 79000::numeric, 50, 'https://cdn.hstatic.net/products/1000360022/img_1469_609a5c190db746a28f2fa6c811aa055f_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/img_1469_609a5c190db746a28f2fa6c811aa055f_large.jpg"],"Xanh Dương":["https://cdn.hstatic.net/products/1000360022/img_1459_dec8ded015594487bf5d3a831ce0274a_large.jpg"],"Xanh Lá":["https://cdn.hstatic.net/products/1000360022/img_1463_b9286bbb1eb84ebc917adcd70936b1b1_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Aether Weave Form Slim', 'Xanh,Trắng,Đen,Xám', 'S,M,L,XL,XXL', 399000::numeric, 149000::numeric, 48, 'https://cdn.hstatic.net/products/1000360022/img_4375_f9cd2f1f6e6c4df4953725d50ab91ea5_large.jpg', '{"Xanh":["https://cdn.hstatic.net/products/1000360022/img_4375_f9cd2f1f6e6c4df4953725d50ab91ea5_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/img_4378_27d893c2f61a4f90b129b0fae71269fe_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/img_4371_51c5c7b3b6174f96934bf79d2b1c2e84_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/img_4380_874e322a8e77488cbdb441291eb2ccd2_large.jpg"]}'::jsonb),
        ('Set đồ', 'Set Đồ Nam Ngắn ORGNLS EST.19 Form Regular', 'Áo Thun Đen,Áo Thun Tím,Quần Short Đen,Quần Short Tím', 'S,M,L,XL,XXL', 99000::numeric, NULL::numeric, 20, 'https://cdn.hstatic.net/products/1000360022/img_4355_f66b186960f64ee791cb6c3b88cc6615_large.jpg', '{"Áo Thun Đen":["https://cdn.hstatic.net/products/1000360022/img_4355_f66b186960f64ee791cb6c3b88cc6615_large.jpg"],"Áo Thun Tím":["https://cdn.hstatic.net/products/1000360022/img_4346_09c3a04db23d4697b63d2385fa8512c7_large.jpg"],"Quần Short Đen":["https://cdn.hstatic.net/products/1000360022/img_4359_f4346fb83c354f08971bdc1791ef0a0d_large.jpg"],"Quần Short Tím":["https://cdn.hstatic.net/products/1000360022/img_4350_a62fe6608c104b02b9724ef711ea6e91_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Mắt Kính Nam Gọng Vuông Bản To Đen Trong Suốt', 'Đen', 'Freesize', 299000::numeric, 269100::numeric, 16, 'https://cdn.hstatic.net/products/1000360022/img_0631_9bfd01343ea547e595c677c8a02ea683_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/img_0631_9bfd01343ea547e595c677c8a02ea683_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Mắt Kính Nam Gọng Mắt Mèo Vuông Đen Trong', 'Đen', 'Freesize', 299000::numeric, 269100::numeric, 29, 'https://cdn.hstatic.net/products/1000360022/img_0886-_5a97547f67094e1685365ff362b4e12d_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/img_0886-_5a97547f67094e1685365ff362b4e12d_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Mắt Kính Nam Gọng Kim Loại Oval Nâu Trong', 'Nâu Trong', 'Freesize', 299000::numeric, 149000::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/img_1015_8bd587ab689a41769c8647fdf4362920_large.jpg', '{"Nâu Trong":["https://cdn.hstatic.net/products/1000360022/img_1015_8bd587ab689a41769c8647fdf4362920_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Nam Essential Stretch Pants Form Regular', 'Trắng,Xanh Đen,Đen', '29,30,31,32,33,34,36', 349000::numeric, 149000::numeric, 21, 'https://cdn.hstatic.net/products/1000360022/quan_short_nam_essential_stretch_pants_form_regular_0ffff109b6cc4b3a9989d276d143201a_large.jpg', '{"Trắng":["https://cdn.hstatic.net/products/1000360022/quan_short_nam_essential_stretch_pants_form_regular_0ffff109b6cc4b3a9989d276d143201a_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/quan_short_nam_essential_stretch_pants_form_regular_2_b4bfa642102f4b13b86a170058298e4b_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan_short_nam_essential_stretch_pants_form_regular_1_8ee6e46a4d834bb39be7768b53f44b1b_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Cotton Tay Dài Soft Touch Gingham Form Regular', 'Caro Hồng,Caro Be', 'S,M,L,XL,XXL', 349000::numeric, 99000::numeric, 34, 'https://cdn.hstatic.net/products/1000360022/img_8568_34351ccd82d84820aa0c41717413a97b_large.jpg', '{"Caro Hồng":["https://cdn.hstatic.net/products/1000360022/img_8568_34351ccd82d84820aa0c41717413a97b_large.jpg"],"Caro Be":["https://cdn.hstatic.net/products/1000360022/img_8565_b823b7d52d91441c918bfb4871152701_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam PanelX Form Regular', 'Xám,Đen', 'S,M,L,XL,XXL', 379000::numeric, 249000::numeric, 41, 'https://cdn.hstatic.net/products/1000360022/ao-polo-nam-cotton-panelx-form-regular65_af16d4c0d28f44eabb59418dae3ca8ec_large.jpg', '{"Xám":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-cotton-panelx-form-regular65_af16d4c0d28f44eabb59418dae3ca8ec_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-cotton-panelx-form-regular63_5c049b51e34b4dab82ca4fb6d9456ae0_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Ngắn Cuban Floral Linen Shirt For Summer Form Relaxed', 'Đen,Trắng,Xanh Đen', 'S,M,L,XL,XXL', 99000::numeric, NULL::numeric, 8, 'https://cdn.hstatic.net/products/1000360022/o-mi-nam-tay-ngan-cuban-floral-linen-shirt-for-summer-form-relaxed0802_b73d33d408cb46e4b752408dba86b605_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/o-mi-nam-tay-ngan-cuban-floral-linen-shirt-for-summer-form-relaxed0802_b73d33d408cb46e4b752408dba86b605_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/o-mi-nam-tay-ngan-cuban-floral-linen-shirt-for-summer-form-relaxed0798_1a5c3bacef7a42a3aec448ffd98b02d6_large.jpg"],"Xanh Đen":["https://cdn.hstatic.net/products/1000360022/o-mi-nam-tay-ngan-cuban-floral-linen-shirt-for-summer-form-relaxed0804_634026328a414df88532de65254f8273_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Tây Nam Basic Form Slim', 'Nâu,Be,Đen,Xám', '29,30,31,32,33,34,36', 349000::numeric, 99000::numeric, 46, 'https://cdn.hstatic.net/products/1000360022/img_1301_2d0a6b5c393d47ee9b349282fa973d0c_large.jpg', '{"Nâu":["https://cdn.hstatic.net/products/1000360022/img_1301_2d0a6b5c393d47ee9b349282fa973d0c_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/img_1305_bfdb10305fc74d28af66042555855246_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/img_1309_0c3e96c8d122481ebcd5a7736f40a513_large.jpg"],"Xám":["https://cdn.hstatic.net/products/1000360022/img_1306_809592ebd0b7497a90f18f9aadc85e48_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Ống Ôm StrecthBand Form Slim', 'Nâu,Đen', '29,30,31,32,33,34,36', 479000::numeric, 249000::numeric, 35, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-ong-om-strecthband-form-slim3_ab1b02ada3da4a1eace243273fba1733_large.jpg', '{"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-ong-om-strecthband-form-slim3_ab1b02ada3da4a1eace243273fba1733_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-ong-om-strecthband-form-slim6_b6c6bf4af07d4ea4a6c0759f5633fdaa_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Jeans Nam Siêu Nhẹ ICON105 Lightweight Offwhite Form Loose', 'White', 'S,M,L,XL,XXL', 649000::numeric, 399000::numeric, 14, 'https://cdn.hstatic.net/products/1000360022/img_1273_d483ed137f64408294d7cd3e07fff995_large.jpg', '{"White":["https://cdn.hstatic.net/products/1000360022/img_1273_d483ed137f64408294d7cd3e07fff995_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Blazer Nam Versa Regular Vải Twill Form Regular', 'Đen,Be Đậm', 'S,M,L,XL,XXL', 899000::numeric, 349000::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/ao-blazer-nam-versa-regular-vai-twill-form-regular_479f7f2914994d6a8872c0b014a07519_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/ao-blazer-nam-versa-regular-vai-twill-form-regular_479f7f2914994d6a8872c0b014a07519_large.jpg"],"Be Đậm":["https://cdn.hstatic.net/products/1000360022/img_9750_6a174e2b3c7b4aec816d94c5ffd91a49_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Classic Five Form Slim', 'Đen,Nâu,Trắng', '29,30,31,32,33,34,36', 449000::numeric, 249000::numeric, 48, 'https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-classic-five-form-slim787_f12e8cccb4a84dd296c54237cda411ca_large.jpg', '{"Đen":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-classic-five-form-slim787_f12e8cccb4a84dd296c54237cda411ca_large.jpg"],"Nâu":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-classic-five-form-slim792_db49edb00cda494f99548d17fa77412a_large.jpg"],"Trắng":["https://cdn.hstatic.net/products/1000360022/quan-kaki-nam-classic-five-form-slim795_a6366ced8b9c4d3087a771c9ab55387f_large.jpg"]}'::jsonb),
        ('Set đồ', 'Set Đồ Nam Oxford Vignette ICDN Star', 'Áo Sơ Mi Sọc Xám,Quần Short Sọc Xám', 'S,M,L,XL,XXL', 99000::numeric, NULL::numeric, 26, 'https://product.hstatic.net/1000360022/product/id-2102a_5566437fa22a4b7c80aae1b52fe09f72_large.jpg', '{"Áo Sơ Mi Sọc Xám":["https://product.hstatic.net/1000360022/product/id-2102a_5566437fa22a4b7c80aae1b52fe09f72_large.jpg"],"Quần Short Sọc Xám":["https://product.hstatic.net/1000360022/product/id-2106a_90e3be4ed8e848c383d968c6d00c9e51_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jean Nam Dài Lưng Thun Faded Wash Form Baggy', 'Xanh Nhạt,Xanh Đậm', '29,30,31,32,33,34,36', 549000::numeric, 299000::numeric, 28, 'https://product.hstatic.net/1000360022/product/id-2660a_af4426d03d6843a6b99dd3d5e8a2b3b1_large.jpg', '{"Xanh Nhạt":["https://product.hstatic.net/1000360022/product/id-2660a_af4426d03d6843a6b99dd3d5e8a2b3b1_large.jpg"],"Xanh Đậm":["https://product.hstatic.net/1000360022/product/id-2657a_e8c82c355dbb41bb92db40f73311a29b_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Ống Ôm Button Sidetab Form Slim', 'Xám,Nâu Rêu,Đen', '29,30,31,32,33,34,36', 449000::numeric, 299000::numeric, 27, 'https://product.hstatic.net/1000360022/product/id-1974a_0bacedf0f7454499b7fa20ae91ddcb71_large.jpg', '{"Xám":["https://product.hstatic.net/1000360022/product/id-1974a_0bacedf0f7454499b7fa20ae91ddcb71_large.jpg"],"Nâu Rêu":["https://product.hstatic.net/1000360022/product/id-2008a_5a5bb918e34d435c9aad7e16c2587745_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/id-2009a_0f14cb41a3614891b5748d554b4f985a_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Jeans Nam Hoạ Tiết Incredible Form Regular', 'Xám', 'S,M,L,XL,XXL', 649000::numeric, 449000::numeric, 12, 'https://product.hstatic.net/1000360022/product/id-1759a_bbf652a0dfec4d33b4f416e8592a45df_large.jpg', '{"Xám":["https://product.hstatic.net/1000360022/product/id-1759a_bbf652a0dfec4d33b4f416e8592a45df_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jean Nam Siêu Nhẹ Ống Suông Light Grey ICON105 Form Straight', 'Light Grey', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 35, 'https://product.hstatic.net/1000360022/product/id-2388a_c5bbb17c0c5b45cb9bf6e61b2198de7c_large.jpg', '{"Light Grey":["https://product.hstatic.net/1000360022/product/id-2388a_c5bbb17c0c5b45cb9bf6e61b2198de7c_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Ống Suông DualPocket Edge Form Straight', 'Kem,Be,Đen', '29,30,31,32,33,34,36', 529000::numeric, 349000::numeric, 19, 'https://product.hstatic.net/1000360022/product/id-2111a_41d4ca885c5648e9a6a008706e5e6fa1_large.jpg', '{"Kem":["https://product.hstatic.net/1000360022/product/id-2111a_41d4ca885c5648e9a6a008706e5e6fa1_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/vinh2065a_ed2115a81f4543c7b2ef3ab2d03aec1a_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/vinh2067a_1cf7cd25dbc94bad9871b2ad5d4a9f27_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Nhẹ Ống Suông Indigo ICON105 Form Straight', 'Raw Indigo', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 40, 'https://product.hstatic.net/1000360022/product/quan-jean-nam-sieu-nhe-ong-suong-indigo-icon105-form-straight_3_5009026bc9724279b475bb83082e38fa_large.jpg', '{"Raw Indigo":["https://product.hstatic.net/1000360022/product/quan-jean-nam-sieu-nhe-ong-suong-indigo-icon105-form-straight_3_5009026bc9724279b475bb83082e38fa_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam ProCOOL New Gen Seam Sealing Form Slim Fit', 'Tím,Be,Đen,Trắng', 'S,M,L,XL,XXL', 329000::numeric, 99000::numeric, 37, 'https://product.hstatic.net/1000360022/product/ao-thun-nam-tron-procool-new-gen-seam-sealing-form-slim__13__0dc0e86944f04bd2bf77f0fb868f61cb_large.jpg', '{"Tím":["https://product.hstatic.net/1000360022/product/ao-thun-nam-tron-procool-new-gen-seam-sealing-form-slim__13__0dc0e86944f04bd2bf77f0fb868f61cb_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/ao-thun-nam-tron-procool-new-gen-seam-sealing-form-slim__5__f7079ced39a14e34b360a8b34c6d0083_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/ao-thun-nam-tron-procool-new-gen-seam-sealing-form-slim__12__fa922731944a414aa0a0c843153dc320_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/ao-thun-nam-tron-procool-new-gen-seam-sealing-form-slim__9__57beb865776b431b8be7c9ba8e1eb06d_large.jpg"]}'::jsonb),
        ('Áo khoác', 'Áo Khoác Vải Dù Chống Tia UV Nam Sun Shield Form Regular', 'Đen,Xám', 'S,M,L,XL,XXL', 540000::numeric, 486000::numeric, 34, 'https://product.hstatic.net/1000360022/product/ao-khoac-vai-du-chong-tia-uv-nam-sun-shield-regular_5db9059c5a134008a6f1ad9cc31904d9_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/ao-khoac-vai-du-chong-tia-uv-nam-sun-shield-regular_5db9059c5a134008a6f1ad9cc31904d9_large.jpg"],"Xám":["https://product.hstatic.net/1000360022/product/id-2711a_ada2b8004e144a3986c6df9a18cbbc06_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam ProCOOL New Gen Seam Sealing Form Slim Fit', 'Trắng,Đen,Be Đậm,Xanh Navy,Tím', 'S,M,L,XL,XXL', 399000::numeric, 299000::numeric, 27, 'https://product.hstatic.net/1000360022/product/id-016518a_0ca6ba51d68d4a53abe68eead3ffa784_large.jpg', '{"Trắng":["https://product.hstatic.net/1000360022/product/id-016518a_0ca6ba51d68d4a53abe68eead3ffa784_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-procool-new-gen-seam-sealing-form-slim__5__c3132ccbabb44658b537edb571c25236_large.jpg"],"Be Đậm":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-procool-new-gen-seam-sealing-form-slim__3__6f27e52f32a441578cd3443acab01db8_large.jpg"],"Xanh Navy":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-procool-new-gen-seam-sealing-form-slim__17__4654d5fd1e72439397c0caa39278d16a_large.jpg"],"Tím":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-procool-new-gen-seam-sealing-form-slim__14__12cbb71271b5490789396d4b33e40463_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Smart Jeans Nam Siêu Co Dãn Xám Trơn Form Smart Fit', 'Grey', '29,30,31,32,33,34,36', 599000::numeric, 449000::numeric, 17, 'https://product.hstatic.net/1000360022/product/frame__qjid0235-mau_moi_8c5096e2dfe74661bee7611dca91bdfb_large.jpg', '{"Grey":["https://product.hstatic.net/1000360022/product/frame__qjid0235-mau_moi_8c5096e2dfe74661bee7611dca91bdfb_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Smart Jeans Nam Siêu Co Dãn Deep Rinse Indigo Form Smart Fit', 'Deep Indigo', '29,30,31,32,33,34,36', 599000::numeric, 449000::numeric, 24, 'https://product.hstatic.net/1000360022/product/id-2738a_314431c60ea847d1a851645daec4bdf8_large.jpg', '{"Deep Indigo":["https://product.hstatic.net/1000360022/product/id-2738a_314431c60ea847d1a851645daec4bdf8_large.jpg"]}'::jsonb),
        ('Set đồ', 'Set Đồ Thun Nam ICDN PanelPlay', 'Áo Thun Trắng,Quần Short Xanh Navy', 'S,M,L,XL,XXL', 99000::numeric, NULL::numeric, 46, 'https://product.hstatic.net/1000360022/product/set-do-thun-nam-icdn-panelplay__3__867ac80799454c2a97e783c415a42bec_large.jpg', '{"Áo Thun Trắng":["https://product.hstatic.net/1000360022/product/set-do-thun-nam-icdn-panelplay__3__867ac80799454c2a97e783c415a42bec_large.jpg"],"Quần Short Xanh Navy":["https://product.hstatic.net/1000360022/product/set-do-thun-nam-icdn-panelplay__2__ff30c0c56c894e9cb5aeb6596b18a5bf_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Mát Ống Ôm ProCOOL Dark Grey Form Slim Fit', 'Dark Grey', '29,30,31,32,33,34,36', 689000::numeric, 620100::numeric, 47, 'https://product.hstatic.net/1000360022/product/quan_jean_nam_sieu_mat_ong_om_procool_dark_grey_form_slim_fit_b05f5625c10749ea8c6f964b7204180b_large.jpg', '{"Dark Grey":["https://product.hstatic.net/1000360022/product/quan_jean_nam_sieu_mat_ong_om_procool_dark_grey_form_slim_fit_b05f5625c10749ea8c6f964b7204180b_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Mát Ống Ôm ProCOOL Light Grey Form Slim', 'Light Grey', '29,30,31,32,33,34,36', 689000::numeric, 620100::numeric, 29, 'https://product.hstatic.net/1000360022/product/quan-jeans-nam-sieu-mat-ong-om-procool-light-grey-form-slim__5__5714cdb51f52442ba2918d9420f2831e_large.jpg', '{"Light Grey":["https://product.hstatic.net/1000360022/product/quan-jeans-nam-sieu-mat-ong-om-procool-light-grey-form-slim__5__5714cdb51f52442ba2918d9420f2831e_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Kaki Nam Adventure Garment-Dye Form Regular', 'Be,Nâu,Rêu', '29,30,31,32,33,34,36', 429000::numeric, 299000::numeric, 43, 'https://product.hstatic.net/1000360022/product/quan-short-nam-chat-lieu-kaki-adventure-garment-dye-form-regular__3__9ff1685a34f244e59b526cb9c793890c_large.jpg', '{"Be":["https://product.hstatic.net/1000360022/product/quan-short-nam-chat-lieu-kaki-adventure-garment-dye-form-regular__3__9ff1685a34f244e59b526cb9c793890c_large.jpg"],"Nâu":["https://product.hstatic.net/1000360022/product/quan-short-nam-chat-lieu-kaki-adventure-garment-dye-form-regular__7__5d2a2c4fb4de4e8a80ba98129565f2e5_large.jpg"],"Rêu":["https://product.hstatic.net/1000360022/product/quan-short-nam-chat-lieu-kaki-adventure-garment-dye-form-regular__4__60553eab6a8d4dff8d71755d4ee04d2e_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Vớ Nam Cổ Thấp Ankle Socks Logo Dệt', 'Đen Logo Ngang,Xám Logo Ngang,Xanh Logo Ngang,Trắng Logo Ngang,Trắng Logo Dọc,Đen Logo Dọc,Đen Sọc,Trắng Sọc,Xám Sọc', 'Freesize', 29000::numeric, 26100::numeric, 11, 'https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__12__c4d6c6d504134ca3a17c75c649f390ee_large.jpg', '{"Đen Logo Ngang":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__12__c4d6c6d504134ca3a17c75c649f390ee_large.jpg"],"Xám Logo Ngang":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__7__9573705ea0384feba4cc38350bfcfdf3_large.jpg"],"Xanh Logo Ngang":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__8__2996fdc411504badbaa965fbb25b0596_large.jpg"],"Trắng Logo Ngang":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__13__fa03818f8c2941f7be24f2d266167d37_large.jpg"],"Trắng Logo Dọc":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__10__c94451faeb0144c08768d4779022cc77_large.jpg"],"Đen Logo Dọc":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__11__08bcb4b5853744e49dea78c0469513b6_large.jpg"],"Đen Sọc":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__5__a98c5f44b7e94d09bae6130dc04c93f7_large.jpg"],"Trắng Sọc":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__9__7476e98cb55b48678b7e111057c89d14_large.jpg"],"Xám Sọc":["https://product.hstatic.net/1000360022/product/vo-no-show-icondenim-bold-logo-icdn__6__c21b60b609f349e9b76472063d7ef8e5_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Mát Ống Ôm ProCOOL Performance Indigo Form Slim Fit', 'Xanh Indigo', '29,30,31,32,33,34,36', 689000::numeric, 620100::numeric, 31, 'https://product.hstatic.net/1000360022/product/quan-jean-procool-icondenim-coolmax-performance-indigo-slim__6__0ca651ea150f40e3bcf8bf558300303e_large.jpg', '{"Xanh Indigo":["https://product.hstatic.net/1000360022/product/quan-jean-procool-icondenim-coolmax-performance-indigo-slim__6__0ca651ea150f40e3bcf8bf558300303e_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Ống Suông Sidetab Form Crop', 'Đen,Xám,Be', '29,30,31,32,33,34,36', 429000::numeric, 249000::numeric, 39, 'https://product.hstatic.net/1000360022/product/quan-tay-icondenim-sidetab-form-crop__3__f63f35437197480d88a12b20d34d5e3b_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/quan-tay-icondenim-sidetab-form-crop__3__f63f35437197480d88a12b20d34d5e3b_large.jpg"],"Xám":["https://product.hstatic.net/1000360022/product/quan-tay-icondenim-sidetab-form-crop__1__b0a6364417904b90846b5cdf995644e6_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/quan-tay-icondenim-sidetab-form-crop__5__4c749452455d41a99850cdee4b43cf79_large.jpg"]}'::jsonb),
        ('Set đồ', 'Set Đồ Ngắn Jacquard Jean Nam Form Regular', 'Áo Sơ Mi Xanh Đậm,Áo Sơ Mi Xanh Nhạt,Quần Short Xanh Đậm,Quần Short Xanh Nhạt', 'S,M,L,XL,XXL', 279000::numeric, NULL::numeric, 9, 'https://product.hstatic.net/1000360022/product/id-0597a_322b24bad5b5495db02b1772755fa54d_large.jpg', '{"Áo Sơ Mi Xanh Đậm":["https://product.hstatic.net/1000360022/product/id-0597a_322b24bad5b5495db02b1772755fa54d_large.jpg"],"Áo Sơ Mi Xanh Nhạt":["https://product.hstatic.net/1000360022/product/id-0594a_4ac23e6de49a41a9bb512487af84bfb2_large.jpg"],"Quần Short Xanh Đậm":["https://product.hstatic.net/1000360022/product/set-do-ngan-jacquard-jean-nam-form-regular__5__c523c2ecc41f4080b99e0916b0fcd669_large.jpg"],"Quần Short Xanh Nhạt":["https://product.hstatic.net/1000360022/product/set-do-ngan-jacquard-jean-nam-form-regular__3__8212bcc4342446a98fba46adf74ea32e_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Vớ Nam Cổ Cao Mid-Crew Socks Black & White Collection', 'Đen Sọc Trắng,Sọc Đen Trắng,Đen Logo ID,Trắng Sọc Đen,Trắng Logo ID', 'Freesize', 39000::numeric, 35100::numeric, 26, 'https://product.hstatic.net/1000360022/product/vo-mid-crew-icondenim-black-white-collection__2__ef696860d884405f8b3db45e4e87cdfa_large.jpg', '{"Đen Sọc Trắng":["https://product.hstatic.net/1000360022/product/vo-mid-crew-icondenim-black-white-collection__2__ef696860d884405f8b3db45e4e87cdfa_large.jpg"],"Sọc Đen Trắng":["https://product.hstatic.net/1000360022/product/vo-mid-crew-icondenim-black-white-collection__5__651ff35e822d4f6d96c04552565c4601_large.jpg"],"Đen Logo ID":["https://product.hstatic.net/1000360022/product/vo-mid-crew-icondenim-black-white-collection__3__d11bf51c97b34ac194e73ef82192ea79_large.jpg"],"Trắng Sọc Đen":["https://product.hstatic.net/1000360022/product/vo-mid-crew-icondenim-black-white-collection__4__2ab6c19bc91b4ba6bcf98aaea8877a0f_large.jpg"],"Trắng Logo ID":["https://product.hstatic.net/1000360022/product/vo-mid-crew-icondenim-black-white-collection__7__552b304ede6d415f8bd947cebc984ba0_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Combo 3 Vớ Nam Cổ Thấp Ankle Socks Neutral Color Stripe', 'Combo Trắng/ Đen/ Xám', 'Freesize', 89000::numeric, 49000::numeric, 13, 'https://product.hstatic.net/1000360022/product/vo-low-cut-icondenim-neutral-color-stripe__1__d0def16bf4174b6fbb28971fc9e021b5_large.png', '{"Combo Trắng/ Đen/ Xám":["https://product.hstatic.net/1000360022/product/vo-low-cut-icondenim-neutral-color-stripe__1__d0def16bf4174b6fbb28971fc9e021b5_large.png"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Tay Dài Nam Cổ Đức Co Dãn Nhẹ Form Slim', 'Trắng,Be,Xanh Đen,Đen', 'S,M,L,XL,XXL', 399000::numeric, 249000::numeric, 15, 'https://product.hstatic.net/1000360022/product/ao-so-mi-tay-dai-nam-co-duc-co-dan-nhe-form-regular__2__53fc4dfbd9df43208ed95e5fbff5e9fb_large.jpg', '{"Trắng":["https://product.hstatic.net/1000360022/product/ao-so-mi-tay-dai-nam-co-duc-co-dan-nhe-form-regular__2__53fc4dfbd9df43208ed95e5fbff5e9fb_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/ao-so-mi-tay-dai-nam-co-duc-co-dan-nhe-form-regular__5__b05b677bdf1f4590a5f4c6017bcaa244_large.jpg"],"Xanh Đen":["https://product.hstatic.net/1000360022/product/ao-so-mi-tay-dai-nam-co-duc-co-dan-nhe-form-regular__4__33288d1d96cd4339b448200f3ec2825f_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/ao-so-mi-tay-dai-nam-co-duc-co-dan-nhe-form-regular__3__55dcf84fe2154481b93788593130b68c_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Combo Vớ Nam Cổ Thấp Ankle Socks Logo Weaving', 'Combo Trắng/Đen/Xám', 'Freesize', 99000::numeric, 89100::numeric, 46, 'https://product.hstatic.net/1000360022/product/combo-vo--nam-co-thap-ankle-socks-logo-weaving__5__9d48549593bd46b89071e42adc9a3180_large.jpg', '{"Combo Trắng/Đen/Xám":["https://product.hstatic.net/1000360022/product/combo-vo--nam-co-thap-ankle-socks-logo-weaving__5__9d48549593bd46b89071e42adc9a3180_large.jpg"]}'::jsonb),
        ('Phụ kiện', 'Mắt Kính Nam Gọng Kim Loại Elegance UV Protected', 'Amber Grey', 'Freesize', 299000::numeric, 269100::numeric, 18, 'https://product.hstatic.net/1000360022/product/mat-kinh-nam-gong-kim-loai-elegance-sunglasses__5__bb99760bfeb441e5b2500b4228a63753_large.jpg', '{"Amber Grey":["https://product.hstatic.net/1000360022/product/mat-kinh-nam-gong-kim-loai-elegance-sunglasses__5__bb99760bfeb441e5b2500b4228a63753_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Linen Nam Tay Dài Coastal Breeze Form Regular', 'Xanh Đen,Xám Rêu,Nâu,Trắng', 'S,M,L,XL,XXL', 459000::numeric, 413100::numeric, 33, 'https://product.hstatic.net/1000360022/product/ao-so-mi-linen-nam-tay-dai-coastal-breeze-form-regular__2__963f7dc29c2d4187bee877066738f348_large.jpg', '{"Xanh Đen":["https://product.hstatic.net/1000360022/product/ao-so-mi-linen-nam-tay-dai-coastal-breeze-form-regular__2__963f7dc29c2d4187bee877066738f348_large.jpg"],"Xám Rêu":["https://product.hstatic.net/1000360022/product/ao-so-mi-linen-nam-tay-dai-coastal-breeze-form-regular__7__5e3face9bda44f4b88fd3a7f2f7a4f6b_large.jpg"],"Nâu":["https://product.hstatic.net/1000360022/product/ao-so-mi-linen-nam-tay-dai-coastal-breeze-form-regular__8__8234d4b842d84bf29aa26add251c8415_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/ao-so-mi-linen-nam-tay-dai-coastal-breeze-form-regular__9__b608f3f18c3041acab240c105f291b0c_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Kaki Nam Garment Dye Form Regular', 'Nâu Đậm,Xanh Đen,Rêu,Be,Nâu,Hồng,Đen,Trắng', '29,30,31,32,33,34,36', 319000::numeric, 287100::numeric, 49, 'https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__5__dc4e782efc5d46c78489d185a83479dc_large.jpg', '{"Nâu Đậm":["https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__5__dc4e782efc5d46c78489d185a83479dc_large.jpg"],"Xanh Đen":["https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__7__00e33772dda3452992b41cbd3b3b2df3_large.jpg"],"Rêu":["https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__1__fa94142a040b4c45baf546cd4df98323_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__9__87e8fbf91b3746f9ac1a47a52abd23e2_large.jpg"],"Nâu":["https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__8__a712bbce8f0a4827a735e16d761d4dda_large.jpg"],"Hồng":["https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__4__bf8637b65f6c46ba9c8a33de8ad27242_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__2__c7defb1c94c145719039f4941f18d99d_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/quan-short-icondenim-khakis-garment-dye__13__b89179c86c514fc59a47587c40d3b506_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Ống Ôm DetailLine Form Slim Straight', 'Trắng,Đen,Nâu Nhạt', '29,30,31,32,33,34,36', 419000::numeric, 249000::numeric, 27, 'https://product.hstatic.net/1000360022/product/quan-khakis-icondenim-detailline-slim-straight__6__52525b28b5e54341b49487332007759e_large.jpg', '{"Trắng":["https://product.hstatic.net/1000360022/product/quan-khakis-icondenim-detailline-slim-straight__6__52525b28b5e54341b49487332007759e_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/quan-khakis-icondenim-detailline-slim-straight__3__d75ce646c2c640ccb2b9a50882884005_large.jpg"],"Nâu Nhạt":["https://product.hstatic.net/1000360022/product/quan-khakis-icondenim-detailline-slim-straight__2__921b59d21454486d80db8ad720ffaed8_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Ống Suông Cargo ICDN Tag Form Straight', 'Kem,Xám Rêu,Đen', '29,30,31,32,33,34,36', 479000::numeric, 299000::numeric, 27, 'https://product.hstatic.net/1000360022/product/quan-kaki-cargo-icondenim-icdn-tag__4__2d00c781e3f4479fb56b539a167520a6_large.jpg', '{"Kem":["https://product.hstatic.net/1000360022/product/quan-kaki-cargo-icondenim-icdn-tag__4__2d00c781e3f4479fb56b539a167520a6_large.jpg"],"Xám Rêu":["https://product.hstatic.net/1000360022/product/quan-kaki-cargo-icondenim-icdn-tag__1__e86ccdbf0208494d8190682f86848f6e_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/quan-kaki-cargo-icondenim-icdn-tag__2__ad8493c9529b4962bea5139569401528_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Vải Nano Nam Tay Dài Anti-Wrinkle Form Slim', 'Trắng,Đen', 'S,M,L,XL,XXL', 389000::numeric, 99000::numeric, 17, 'https://product.hstatic.net/1000360022/product/ao-so-mi-vai-nano-nam-tay-dai-anti-wrinkle-form-slim__7__517e61bbfda24f15a1b18ad742279902_large.jpg', '{"Trắng":["https://product.hstatic.net/1000360022/product/ao-so-mi-vai-nano-nam-tay-dai-anti-wrinkle-form-slim__7__517e61bbfda24f15a1b18ad742279902_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/ao-so-mi-vai-nano-nam-tay-dai-anti-wrinkle-form-slim__5__275a4480b9c1481bad8ad2610b4e641c_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Mát Ống Ôm ProCOOL Light Blue Form Slim Fit', 'Light Blue', '29,30,31,32,33,34,36', 689000::numeric, 620100::numeric, 22, 'https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-light-blue-form-slim-fit__2__50d57b0d17964bed83f000cfe3518bce_large.jpg', '{"Light Blue":["https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-light-blue-form-slim-fit__2__50d57b0d17964bed83f000cfe3518bce_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Mát Ống Ôm ProCOOL Black Form Slim Fit', 'Black', '29,30,31,32,33,34,36', 689000::numeric, 620100::numeric, 27, 'https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-black-form-slim__7__832e3dc534684a37924c89c6ec292f96_large.jpg', '{"Black":["https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-black-form-slim__7__832e3dc534684a37924c89c6ec292f96_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Mát Ống Ôm ProCOOL Dark Blue Form Slim Fit', 'Dark Blue', '29,30,31,32,33,34,36', 689000::numeric, 620100::numeric, 27, 'https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-dark-blue-form-slim-fit__2__5f6cd7f2d84c416e9c64fe6e379df682_large.jpg', '{"Dark Blue":["https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-dark-blue-form-slim-fit__2__5f6cd7f2d84c416e9c64fe6e379df682_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Mát Ống Ôm ProCOOL Blue Form Slim Fit', 'Blue', '29,30,31,32,33,34,36', 689000::numeric, 620100::numeric, 39, 'https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-blue-form-slim-fit__2__01bb5d24a9a14131a201fb7ed5d9449a_large.jpg', '{"Blue":["https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-blue-form-slim-fit__2__01bb5d24a9a14131a201fb7ed5d9449a_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Mát Ống Ôm ProCOOL Sand Blue Form Slim Fit', 'Sand Blue', '29,30,31,32,33,34,36', 689000::numeric, 449000::numeric, 30, 'https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-sand-blue-form-slim-fit__2__13bc73bbf2d14424b599e38ec61bdcd8_large.jpg', '{"Sand Blue":["https://product.hstatic.net/1000360022/product/quan-jean-nam-ong-om-procool-sand-blue-form-slim-fit__2__13bc73bbf2d14424b599e38ec61bdcd8_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Trơn ProCOOL Seam Sealing Form Slim', 'Đen,Xanh Đen,Cam Nâu,Rêu Xám,Trắng,Be,Be Rêu', 'S,M,L,XL,XXL', 389000::numeric, 350100::numeric, 10, 'https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-ep-diem-procool-seam-sealing-form-slim__9__7ddad8bde72a47c1b61e5252105d89b4_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-ep-diem-procool-seam-sealing-form-slim__9__7ddad8bde72a47c1b61e5252105d89b4_large.jpg"],"Xanh Đen":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-ep-diem-procool-seam-sealing-form-slim__10__e2e24cf981174d74a2c4a62d81fc7f10_large.jpg"],"Cam Nâu":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-ep-diem-procool-seam-sealing-form-slim__12__7617d4f748fe4ffe8ca16299b9573f37_large.jpg"],"Rêu Xám":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-ep-diem-procool-seam-sealing-form-slim__11__e3448d19ad1549e68ebdaaaa82c08ddb_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-ep-diem-procool-seam-sealing-form-slim__13__b0e7090af46b4097a6a9e40bc808ebaa_large.jpg"],"Be":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tron-procool-seam-sealing-form-slim__1__752cc5eb8394429a9d6b1b6c09f65101_large.jpg"],"Be Rêu":["https://cdn.hstatic.net/products/1000360022/ao-polo-nam-tron-procool-seam-sealing-form-slim__2__73521f0a7f75480d8932aec2442d7377_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Ống Suông Co Giãn Basic Form Straight', 'Be,Đen,Xám Nhạt,Xám Đậm', '29,30,31,32,33,34,36', 449000::numeric, 404100::numeric, 29, 'https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-suong-co-gian-basic-form-straight__1__2ecacec0c2b44d04ac7d261ca6adf128_large.jpg', '{"Be":["https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-suong-co-gian-basic-form-straight__1__2ecacec0c2b44d04ac7d261ca6adf128_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-suong-co-gian-basic-form-straight__10__60a518ac0bc349f8a64d07f102d0d564_large.jpg"],"Xám Nhạt":["https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-suong-co-gian-basic-form-straight__8__1d35dd101cde47078269009a2b054e0e_large.jpg"],"Xám Đậm":["https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-suong-co-gian-basic-form-straight__9__c1ae79fcb65a487a8233256902ac9d0e_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Denim Nam Wash Basic Color Form Slim', 'Xanh Nhạt,Xanh Đậm,Xám Đậm', '29,30,31,32,33,34,36', 420000::numeric, 299000::numeric, 50, 'https://product.hstatic.net/1000360022/product/quan-short-denim-nam-wash-basic-color-form-slim__9__487530470aa544e0ad459bd1825c305d_large.jpg', '{"Xanh Nhạt":["https://product.hstatic.net/1000360022/product/quan-short-denim-nam-wash-basic-color-form-slim__9__487530470aa544e0ad459bd1825c305d_large.jpg"],"Xanh Đậm":["https://product.hstatic.net/1000360022/product/quan-short-denim-nam-wash-basic-color-form-slim__3__6c059fcbe80b4b8e9a027585677e9efa_large.jpg"],"Xám Đậm":["https://product.hstatic.net/1000360022/product/quan-short-denim-nam-wash-basic-color-form-slim__4__fe54f5cbe2e74db48a805f823ffc6b80_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Tây Nam Ống Ôm Basic Trousers Form Slim', 'Xám Nhạt,Xám Đậm,Đen,Xanh Đen', '29,30,31,32,33,34,36', 390000::numeric, 351000::numeric, 40, 'https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-om-basic-trousers-form-slim-de-phoi_1b7460a50b7b45ca852ef514cd64fcf7_large.jpg', '{"Xám Nhạt":["https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-om-basic-trousers-form-slim-de-phoi_1b7460a50b7b45ca852ef514cd64fcf7_large.jpg"],"Xám Đậm":["https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-om-basic-trousers-form-slim-chinh-hang_8ca17bd48eb44ea59e43e1d0dbfdf228_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-om-basic-trousers-form-slim-dep-nhat_5518327cd91645eb8a89532e34f6cb95_large.png"],"Xanh Đen":["https://product.hstatic.net/1000360022/product/quan-tay-nam-ong-om-basic-trousers-form-slim__1__e0ad98e4dc344a61b52b15b2a5e24875_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Ống Ôm Fundamental Form Slim', 'Kem,Xám,Đen', '29,30,31,32,33,34,36', 420000::numeric, 378000::numeric, 11, 'https://product.hstatic.net/1000360022/product/quan-kaki-nam-ong-suong-fundamental-form-slim-mau-be_8a72ab95e29045b2a8d76efadb691354_large.jpg', '{"Kem":["https://product.hstatic.net/1000360022/product/quan-kaki-nam-ong-suong-fundamental-form-slim-mau-be_8a72ab95e29045b2a8d76efadb691354_large.jpg"],"Xám":["https://product.hstatic.net/1000360022/product/quan-kaki-nam-ong-suong-fundamental-form-slim-mau-nau_5916da788f0249ce8edcaaac07720715_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/quan-kaki-nam-ong-suong-fundamental-form-slim-mau-den_417a7aaaffae4f88a8b0bb8d604ca45e_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Linen Nam Tay Dài Pale Wave Form Regular', 'Trắng,Be,Xanh Nhạt,Cam Nhạt,Đen', 'S,M,L,XL,XXL', 390000::numeric, 299000::numeric, 42, 'https://product.hstatic.net/1000360022/product/ao-so-mi-trang-nam_d173696d6c7a415c8401fd80d5d6fd90_large.jpg', '{"Trắng":["https://product.hstatic.net/1000360022/product/ao-so-mi-trang-nam_d173696d6c7a415c8401fd80d5d6fd90_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/id-008381aa_cde361ec2ced4a34809036bb5b160c17_large.jpg"],"Xanh Nhạt":["https://product.hstatic.net/1000360022/product/id-008378aa_b828777fa4aa499093b7b470ff816c6e_large.jpg"],"Cam Nhạt":["https://product.hstatic.net/1000360022/product/id-008383aa_eee065ee1cb1454b838d3f94fe141c12_large.jpg"],"Đen":["https://cdn.hstatic.net/products/1000360022/img_2792_657bb3d4a3ec440ababcd7cd52ba1067_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Họa Tiết Phối Viền Orgnls Take A Move Form Regular', 'Trắng,Xanh Đen,Đen,Be,Xám,Đỏ', 'S,M,L,XL,XXL', 330000::numeric, 297000::numeric, 50, 'https://product.hstatic.net/1000360022/product/id-007372a_42c06b06cec34439b052b5d25a72c025_large.jpg', '{"Trắng":["https://product.hstatic.net/1000360022/product/id-007372a_42c06b06cec34439b052b5d25a72c025_large.jpg"],"Xanh Đen":["https://product.hstatic.net/1000360022/product/id-008311a_765db41223864f459e8d1f47b32949c6_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/id-007320a_10f65b36b5ac4c04bcadcf4de504bc5c_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/id-008217a_5e03703467d240b69769258084e10a7d_large.jpg"],"Xám":["https://product.hstatic.net/1000360022/product/id-009311_70121de93add46e4aece989c1aabcd07_large.png"],"Đỏ":["https://product.hstatic.net/1000360022/product/id-012996a_73449c43fdd448c2bac98d57bc999e53_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Jean Nam Denim Co Dãn Classic Form Regular', 'Trắng,Đen,Xám', '29,30,31,32,33,34,36', 350000::numeric, 299000::numeric, 25, 'https://product.hstatic.net/1000360022/product/id-006618a_d5cb8a8729bb46ed85e0fbbd5ade90fe_large.jpg', '{"Trắng":["https://product.hstatic.net/1000360022/product/id-006618a_d5cb8a8729bb46ed85e0fbbd5ade90fe_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/id-006612a_e0f92338dbc146dfb47b239fd6a0eaeb_large.jpg"],"Xám":["https://product.hstatic.net/1000360022/product/id-006607a_2eee160be630479e867c9e71ac58f9e3_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Boxer Cooling Seam Press', 'Đen,Trắng,Be', '29,30,31,32,33,34,36', 120000::numeric, 99000::numeric, 15, 'https://product.hstatic.net/1000360022/product/id-007056a_d34da713d9f143c69b36d1b9eb12de09_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/id-007056a_d34da713d9f143c69b36d1b9eb12de09_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/id-007065a_f7153cf2128845aa9a4304aeb238624d_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/id-007058a_7c13b61646934f988a47b47c9ad956e8_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Linen Nam Tay Ngắn Cuban CigarCraft Form Relaxed', 'Đen,Xanh,Trắng,Be', 'S,M,L,XL,XXL', 350000::numeric, 315000::numeric, 44, 'https://product.hstatic.net/1000360022/product/id-005941a_e9b8e393074b4273b8f420c169c6e3ab_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/id-005941a_e9b8e393074b4273b8f420c169c6e3ab_large.jpg"],"Xanh":["https://product.hstatic.net/1000360022/product/id-005941aa_f3572838121b4ac9ad3e3d7569e5200b_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/ao-so-mi-linen-nam-tay-ngan-cuban-cigarcraft-form-relaxed_067effeb85404f0cb868e54e1708de3c_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/id-005956a_6c4a86fa5e2448bb84f5c47f91727adb_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Phối Viền Tay Impressive Prospect Form Regular', 'Đen', 'S,M,L,XL,XXL', 390000::numeric, 351000::numeric, 36, 'https://product.hstatic.net/1000360022/product/id-005721a_ebcd145bba1442db9a1713b63df4cf54_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/id-005721a_ebcd145bba1442db9a1713b63df4cf54_large.jpg"]}'::jsonb),
        ('Áo thun', 'Áo Thun Nam Họa Tiết Orgnls College Graphic Form Regular', 'Đen,Đen Chữ Đen,Kem,Nâu,Xám Đậm,Trắng', 'S,M,L,XL,XXL', 319000::numeric, 287100::numeric, 41, 'https://product.hstatic.net/1000360022/product/id-005371a_7f24251e21e64ec1b05c6c38fcf98622_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/id-005371a_7f24251e21e64ec1b05c6c38fcf98622_large.jpg"],"Đen Chữ Đen":["https://product.hstatic.net/1000360022/product/id-005370a_10dd626f071d4b24a46e6e74d73abcc9_large.jpg"],"Kem":["https://product.hstatic.net/1000360022/product/id-005418a_973e181897134cbb8ec381b0fc99ce2f_large.jpg"],"Nâu":["https://product.hstatic.net/1000360022/product/id-005373a_f9d0667f26f44c8b8f063e4d1677e7d3_large.jpg"],"Xám Đậm":["https://product.hstatic.net/1000360022/product/id-005375a_0cbe18ddece548b486c9d1c2e4f32856_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/id-005419a_4fe4b340012c45d3a959f210362606b5_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Nhẹ Ống Suông Xám Đen Trơn ICON105 Form Straight', 'Dark Grey', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 15, 'https://product.hstatic.net/1000360022/product/uan-jean-nam-xam-den-tron-ong-suong-sieu-nhe-icon105-form-straight__2__4a5eaa22f28d492584f7f49bcd53ac5e_large.jpg', '{"Dark Grey":["https://product.hstatic.net/1000360022/product/uan-jean-nam-xam-den-tron-ong-suong-sieu-nhe-icon105-form-straight__2__4a5eaa22f28d492584f7f49bcd53ac5e_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Nhẹ Ống Suông Heavy Wash Retro ICON105 Form Straight', 'Green Cast', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 40, 'https://product.hstatic.net/1000360022/product/jean-nam-anh-xanh-la-tron-ong-suong-sieu-nhe-icon105-form-straight__2__fa6be75546a744ebad1ff91b68e4f44a_large.jpg', '{"Green Cast":["https://product.hstatic.net/1000360022/product/jean-nam-anh-xanh-la-tron-ong-suong-sieu-nhe-icon105-form-straight__2__fa6be75546a744ebad1ff91b68e4f44a_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Nhẹ Ống Suông Đen ICON105 Form Straight', 'Đen', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 31, 'https://product.hstatic.net/1000360022/product/id-003823a_bb1f75468d86490895f8ab6780ce9c44_large_1e0105b577514fd8b8c1089e4663b62b_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/id-003823a_bb1f75468d86490895f8ab6780ce9c44_large_1e0105b577514fd8b8c1089e4663b62b_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Nhẹ Ống Suông Xanh Nhạt ICON105 Form Straight', 'Xanh', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 42, 'https://product.hstatic.net/1000360022/product/n-jean-nam-xanh-nhat-tron-ong-suong-sieu-nhe-icon105-form-straight__2__9553cd35a193472aab63a30222c7a591_large.jpg', '{"Xanh":["https://product.hstatic.net/1000360022/product/n-jean-nam-xanh-nhat-tron-ong-suong-sieu-nhe-icon105-form-straight__2__9553cd35a193472aab63a30222c7a591_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Jeans Nam Siêu Nhẹ Ống Suông Xanh Nhạt Trơn ICON105 Form Straight', 'Xanh Nhạt', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 27, 'https://product.hstatic.net/1000360022/product/quan-jean-nam-xanh-nhat-tron-ong-suong-icon105-form-straight__2__40b5701ccc614c08ad079468fed03c72_large.jpg', '{"Xanh Nhạt":["https://product.hstatic.net/1000360022/product/quan-jean-nam-xanh-nhat-tron-ong-suong-icon105-form-straight__2__40b5701ccc614c08ad079468fed03c72_large.jpg"]}'::jsonb),
        ('Áo polo', 'Áo Polo Nam Trơn Urban Essence Form Regular', 'Trắng,Đen,Rêu Đậm,Rêu,Xanh Navy,Be,Nâu', 'S,M,L,XL,XXL', 380000::numeric, 342000::numeric, 26, 'https://product.hstatic.net/1000360022/product/id-005471a_2cd82f610335459dae532dd4a44a7462_large.jpg', '{"Trắng":["https://product.hstatic.net/1000360022/product/id-005471a_2cd82f610335459dae532dd4a44a7462_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/id-005378a_846077cdc2c34d4ebcd1a79bec0ebbd2_large.jpg"],"Rêu Đậm":["https://product.hstatic.net/1000360022/product/ao-polo-nam-tron-urban-essence-form-regular__2__f7cc25a0c069419d801c49c50209e2cb_large.jpg"],"Rêu":["https://product.hstatic.net/1000360022/product/id-005377a_d0fab4a1e5eb4c78a9e38d31ff2090a2_large.jpg"],"Xanh Navy":["https://product.hstatic.net/1000360022/product/id-005382a_3c0cdf766067486684ae58f54350a37c_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/id-005422a_41e4d1bfb084470481e397f7bb821655_large.jpg"],"Nâu":["https://product.hstatic.net/1000360022/product/id-005381a_cb911ee4f1914356846cadc4e6a2b5cc_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Bamboo Nam Tay Dài Co Dãn Vertical Stripe Form Regular', 'Sọc Xanh', 'S,M,L,XL,XXL', 390000::numeric, 249000::numeric, 47, 'https://product.hstatic.net/1000360022/product/id-002715a_cf324470a9424cab99e170bd704d3859_large.jpg', '{"Sọc Xanh":["https://product.hstatic.net/1000360022/product/id-002715a_cf324470a9424cab99e170bd704d3859_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Kaki Nam Ống Suông Trơn Fit Classic Form Straight', 'Đen,Kem,Be', '29,30,31,32,33,34,36', 480000::numeric, 432000::numeric, 37, 'https://product.hstatic.net/1000360022/product/dsc01966_b0aa7c55c417486c8dc50f7f2d151545_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/dsc01966_b0aa7c55c417486c8dc50f7f2d151545_large.jpg"],"Kem":["https://product.hstatic.net/1000360022/product/dsc01970_8c0e1665d40a482cb07d8620d309d9c7_large.jpg"],"Be":["https://product.hstatic.net/1000360022/product/dsc01965_9dcad99f4c63423e834c8bf2996744c0_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Nam Tay Dài Palewave Densed Stripes Form Slim', 'Sọc Xám,Sọc Xanh Nhạt,Sọc Hồng,Sọc Xanh Lá Nhạt', 'S,M,L,XL,XXL', 350000::numeric, 249000::numeric, 29, 'https://product.hstatic.net/1000360022/product/01__2__1d576ba36c1642ec877afb153d038db9_large.jpg', '{"Sọc Xám":["https://product.hstatic.net/1000360022/product/01__2__1d576ba36c1642ec877afb153d038db9_large.jpg"],"Sọc Xanh Nhạt":["https://product.hstatic.net/1000360022/product/04__1__79c46c733a6e456b8a1b531a86c4eb69_large.jpg"],"Sọc Hồng":["https://product.hstatic.net/1000360022/product/img_9296.1_7c474575290f43eaa872c88e63d62aa3_large.jpg"],"Sọc Xanh Lá Nhạt":["https://product.hstatic.net/1000360022/product/img_9293.1_b10dfdfbf6a749fda8321a787fc5f13a_large.jpg"]}'::jsonb),
        ('Áo sơ mi', 'Áo Sơ Mi Oxford Nam Tay Dài Blank Color Embroider Form Slim', 'Xanh Nhạt,Đen,Trắng,Xanh Đen', 'S,M,L,XL,XXL', 350000::numeric, 279000::numeric, 30, 'https://product.hstatic.net/1000360022/product/02__2__3772339fad454be8887073f82a40f628_large.jpg', '{"Xanh Nhạt":["https://product.hstatic.net/1000360022/product/02__2__3772339fad454be8887073f82a40f628_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/06__2__f8479357f81548dc82c6163433944a40_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/05__2__3daafff47fa443f7a70a592808443b60_large.jpg"],"Xanh Đen":["https://product.hstatic.net/1000360022/product/04__2__1d47b59e88a7444e902297b950ff8818_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Short Kaki Nam Form Slim', 'Be,Đen,Trắng,Xanh Đen', '29,30,31,32,33,34,36', 349000::numeric, 314100::numeric, 31, 'https://product.hstatic.net/1000360022/product/01__9__0dfe36f965bc4a7d913b6bbc29070c53_large.jpg', '{"Be":["https://product.hstatic.net/1000360022/product/01__9__0dfe36f965bc4a7d913b6bbc29070c53_large.jpg"],"Đen":["https://product.hstatic.net/1000360022/product/06__3__57b8383db6f34c53b251bd1b2bc5833c_large.jpg"],"Trắng":["https://product.hstatic.net/1000360022/product/05__6__bdb539919d214390a5b7a3a569dd3512_large.jpg"],"Xanh Đen":["https://product.hstatic.net/1000360022/product/02__7__5401a82e409c4259b664d6540701e218_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Smart Jeans Nam Siêu Co Dãn Đen Trơn Form Smart Fit', 'Đen', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 27, 'https://product.hstatic.net/1000360022/product/dsc06036_e8bede4ad8384c3c88e2ee200a6444c7_large.jpg', '{"Đen":["https://product.hstatic.net/1000360022/product/dsc06036_e8bede4ad8384c3c88e2ee200a6444c7_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Smart Jeans Nam Siêu Co Dãn Xanh Đậm Form Smart Fit', 'Xanh Đậm', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 40, 'https://product.hstatic.net/1000360022/product/a_vuong_42df53108de34426b501d745969c008e_large.jpg', '{"Xanh Đậm":["https://product.hstatic.net/1000360022/product/a_vuong_42df53108de34426b501d745969c008e_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Smart Jeans Nam Siêu Co Dãn Xanh Nhạt Form Smart Fit', 'Xanh Nhạt', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 25, 'https://product.hstatic.net/1000360022/product/dsc00091_c6635eb5f1274a2d94f54f33f9cc456d_large.jpg', '{"Xanh Nhạt":["https://product.hstatic.net/1000360022/product/dsc00091_c6635eb5f1274a2d94f54f33f9cc456d_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Smart Jeans Nam Siêu Co Dãn Xanh Đậm Trơn Form Smart Fit', 'Xanh', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 20, 'https://product.hstatic.net/1000360022/product/dsc00092_487c14f2af6844b8b5d284d537341fa2_large.jpg', '{"Xanh":["https://product.hstatic.net/1000360022/product/dsc00092_487c14f2af6844b8b5d284d537341fa2_large.jpg"]}'::jsonb),
        ('Quần', 'Quần Smart Jeans Nam Siêu Co Dãn Xanh Trơn Form Smart Fit', 'Blue', '29,30,31,32,33,34,36', 599000::numeric, 539100::numeric, 43, 'https://cdn.hstatic.net/products/1000360022/quan-smart-jeans-nam-sieu-co-dan-xanh-tron-form-smart-fit__2__07de8c00eeef4416b1da0d57db1c3f16_large.jpg', '{"Blue":["https://cdn.hstatic.net/products/1000360022/quan-smart-jeans-nam-sieu-co-dan-xanh-tron-form-smart-fit__2__07de8c00eeef4416b1da0d57db1c3f16_large.jpg"]}'::jsonb)
)
INSERT INTO products(
    category_id, name, color, size, price, sale_price, quantity_remaining, gender,
    description, material, image_url, color_images, badge, featured, active
)
SELECT category.category_id, seed.name, seed.colors, seed.sizes, seed.price, seed.sale_price,
       seed.stock, 'NAM',
       'Mẫu tham khảo từ danh sách công khai ICONDENIM; size và tồn kho là dữ liệu kiểm thử.',
       NULL, seed.image_url, seed.color_images, NULL, FALSE, TRUE
FROM seed
JOIN categories category ON category.name = seed.category_name
WHERE NOT EXISTS (
    SELECT 1 FROM products existing WHERE lower(existing.name) = lower(seed.name)
);

SELECT category.name AS loai_san_pham, COUNT(*) AS tong_san_pham
FROM products product
JOIN categories category ON category.category_id = product.category_id
GROUP BY category.name
ORDER BY category.name;

COMMIT;

-- Additive report transactions: 48 paid sales across 2023-2026 and
-- 16 posted warehouse receipts across the four quarters of 2026.
-- Stable codes and ledger checks make this block safe to re-run.
BEGIN;

CREATE TEMP TABLE seed_report_products ON COMMIT DROP AS
SELECT seed.slot,
       product.product_id,
       product.name AS product_name,
       COALESCE(product.sale_price, product.price) AS sale_price,
       product.price AS base_price,
       NULLIF(split_part(COALESCE(product.size, ''), ',', 1), '') AS item_size,
       NULLIF(split_part(COALESCE(product.color, ''), ',', 1), '') AS item_color
FROM (VALUES
    (1, 'Áo thun Relaxed Premium'),
    (2, 'Áo khoác utility Field'),
    (3, 'Polo dệt kim Merino Soft'),
    (4, 'Quần tây suông Daily'),
    (5, 'Polo sọc nhỏ Weekend'),
    (6, 'Polo Pique Everyday'),
    (7, 'Áo thun Graphic Đường phố'),
    (8, 'Polo Knit Tối giản'),
    (9, 'Áo thun Essential Airy'),
    (10, 'Áo thun Heavyweight Signature'),
    (11, 'Áo khoác dạ dáng dài Urban'),
    (12, 'Áo khoác denim Trucker'),
    (13, 'Quần short Tech Daily'),
    (14, 'Quần cargo tapered Flex'),
    (15, 'Quần relaxed denim Nhật'),
    (16, 'Áo khoác bomber Essential')
) AS seed(slot, product_name)
JOIN products product ON product.name = seed.product_name AND product.active = TRUE;

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM seed_report_products) <> 16 THEN
        RAISE EXCEPTION 'Report seed requires all 16 products from the existing catalog.';
    END IF;
    IF EXISTS (SELECT 1 FROM seed_report_products WHERE product_id IS NULL OR item_size IS NULL OR item_color IS NULL) THEN
        RAISE EXCEPTION 'Report seed product variants are incomplete.';
    END IF;
END $$;

CREATE TEMP TABLE seed_report_accounts ON COMMIT DROP AS
SELECT max(customer_id) FILTER (WHERE lower(email) = 'khachhang@example.com') AS buyer_id,
       max(customer_id) FILTER (WHERE lower(email) = 'manager.sales@shop.com') AS sales_manager_id,
       max(customer_id) FILTER (WHERE lower(email) = 'manager.warehouse@shop.com') AS warehouse_manager_id,
       max(customer_id) FILTER (WHERE lower(email) = 'nvkho01@shop.com') AS warehouse_employee_1_id,
       max(customer_id) FILTER (WHERE lower(email) = 'nvkho02@shop.com') AS warehouse_employee_2_id,
       max(customer_id) FILTER (WHERE lower(email) = 'nvkho03@shop.com') AS warehouse_employee_3_id
FROM customers;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM seed_report_accounts
        WHERE buyer_id IS NULL OR sales_manager_id IS NULL OR warehouse_manager_id IS NULL
           OR warehouse_employee_1_id IS NULL OR warehouse_employee_2_id IS NULL OR warehouse_employee_3_id IS NULL
    ) THEN
        RAISE EXCEPTION 'Report seed requires the existing demo customer and warehouse accounts.';
    END IF;
END $$;

CREATE TEMP TABLE seed_report_sales ON COMMIT DROP AS
SELECT sale.sale_no,
       991100000000::bigint + sale.sale_no AS order_code,
       accounts.buyer_id AS customer_id,
       accounts.sales_manager_id,
       make_timestamptz(
           2023 + ((sale.sale_no - 1) / 12),
           ((((sale.sale_no - 1) / 3) % 4) * 3) + ((sale.sale_no - 1) % 3) + 1,
           5 + ((sale.sale_no - 1) % 20), 10, 30, 0, 'Asia/Ho_Chi_Minh'
       ) AS ordered_at,
       product.product_id,
       product.product_name,
       product.item_size,
       product.item_color,
       product.sale_price AS unit_price,
       1 + ((sale.sale_no - 1) % 2) AS quantity
FROM generate_series(1, 48) AS sale(sale_no)
CROSS JOIN seed_report_accounts accounts
JOIN seed_report_products product ON product.slot = ((sale.sale_no - 1) % 16) + 1;

INSERT INTO orders(
    customer_id, order_code, total_amount, discount_amount, shipping_fee, created_at, updated_at,
    status, payment_status, payment_method, delivery_address, stock_released,
    cod_collected_at, cod_collected_amount, cod_collected_by, cod_collection_note
)
SELECT sale.customer_id, sale.order_code, sale.unit_price * sale.quantity, 0, 0,
       sale.ordered_at, sale.ordered_at + INTERVAL '3 days',
       'DELIVERED', 'PAID', 'COD',
       '12 Nguyễn Văn Bảo, Phường 4, Gò Vấp, TP. Hồ Chí Minh', TRUE,
       sale.ordered_at + INTERVAL '2 days', sale.unit_price * sale.quantity,
       sale.sales_manager_id, 'Đã thu COD - giao dịch báo cáo demo.'
FROM seed_report_sales sale
WHERE NOT EXISTS (SELECT 1 FROM orders existing WHERE existing.order_code = sale.order_code);

INSERT INTO order_items(order_id, product_id, quantity, unit_price, size, color)
SELECT orders.order_id, sale.product_id, sale.quantity, sale.unit_price, sale.item_size, sale.item_color
FROM seed_report_sales sale
JOIN orders ON orders.order_code = sale.order_code
WHERE NOT EXISTS (
    SELECT 1 FROM order_items existing
    WHERE existing.order_id = orders.order_id
      AND existing.product_id = sale.product_id
      AND COALESCE(existing.size, '') = COALESCE(sale.item_size, '')
      AND COALESCE(existing.color, '') = COALESCE(sale.item_color, '')
);

WITH seeded_sales AS (
    SELECT orders.order_id, orders.customer_id, orders.created_at,
           item.product_id, SUM(item.quantity)::integer AS quantity
    FROM orders
    JOIN order_items item ON item.order_id = orders.order_id
    WHERE orders.order_code BETWEEN 991100000001 AND 991100000048
      AND NOT EXISTS (
          SELECT 1 FROM inventory_movements movement
          WHERE movement.movement_type = 'SALE_RESERVATION'
            AND movement.reference_type = 'SEED_ORDER'
            AND movement.reference_id = orders.order_id
            AND movement.item_type = 'PRODUCT'
            AND movement.item_id = item.product_id
            AND movement.location = 'SELLABLE'
      )
    GROUP BY orders.order_id, orders.customer_id, orders.created_at, item.product_id
), product_deductions AS (
    SELECT product_id, SUM(quantity)::integer AS quantity
    FROM seeded_sales
    GROUP BY product_id
), updated_products AS (
    UPDATE products product
    SET quantity_remaining = product.quantity_remaining - deduction.quantity,
        updated_at = now()
    FROM product_deductions deduction
    WHERE product.product_id = deduction.product_id
      AND product.quantity_remaining >= deduction.quantity
    RETURNING product.product_id, product.quantity_remaining AS final_quantity
), sale_events AS (
    SELECT sale.*, updated.final_quantity,
           COALESCE(
               SUM(sale.quantity) OVER (
                   PARTITION BY sale.product_id
                   ORDER BY sale.created_at DESC, sale.order_id DESC
                   ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
               ), 0
           )::integer AS later_quantity
    FROM seeded_sales sale
    JOIN updated_products updated ON updated.product_id = sale.product_id
)
INSERT INTO inventory_movements(
    item_type, item_id, location, scope_id, quantity_delta, quantity_after,
    movement_type, reference_type, reference_id, actor_id, actor_name, actor_role, created_at
)
SELECT 'PRODUCT', event.product_id, 'SELLABLE', NULL, -event.quantity,
       event.final_quantity + event.later_quantity, 'SALE_RESERVATION', 'SEED_ORDER', event.order_id,
       customer.customer_id, customer.full_name, customer.role, event.created_at
FROM sale_events event
JOIN customers customer ON customer.customer_id = event.customer_id
ON CONFLICT DO NOTHING;

CREATE TEMP TABLE seed_report_receipt_lines ON COMMIT DROP AS
WITH receipt_headers AS (
    SELECT receipt.receipt_no,
           ((receipt.receipt_no - 1) / 4) + 1 AS quarter_no,
           ((receipt.receipt_no - 1) % 4) + 1 AS employee_slot,
           format('PNH-DEMO-2026-Q%s-WH%s', ((receipt.receipt_no - 1) / 4) + 1,
                  lpad((((receipt.receipt_no - 1) % 4) + 1)::text, 2, '0')) AS receipt_code,
           make_timestamptz(
               2026,
               (((((receipt.receipt_no - 1) / 4) + 1) - 1) * 3) + 1
                   + ((((receipt.receipt_no - 1) % 4)) % 2),
               8 + ((((receipt.receipt_no - 1) % 4)) / 2) * 5,
               10, 0, 0, 'Asia/Ho_Chi_Minh'
           ) AS received_at,
           CASE (((receipt.receipt_no - 1) % 4) + 1)
               WHEN 1 THEN accounts.warehouse_manager_id
               WHEN 2 THEN accounts.warehouse_employee_1_id
               WHEN 3 THEN accounts.warehouse_employee_2_id
               ELSE accounts.warehouse_employee_3_id
           END AS created_by,
           supplier.id AS supplier_id, supplier.code AS supplier_code, supplier.name AS supplier_name,
           (((receipt.receipt_no - 1) * 2) % 16) + 1 AS first_product_slot
    FROM generate_series(1, 16) AS receipt(receipt_no)
    CROSS JOIN seed_report_accounts accounts
    JOIN suppliers supplier ON supplier.code = 'NCC-COTTON-TL'
), receipt_products AS (
    SELECT header.*, product.product_id, product.product_name,
           4 + ((header.receipt_no + product.slot) % 3) AS quantity,
           round(product.base_price * 0.45, 2) AS unit_cost
    FROM receipt_headers header
    JOIN seed_report_products product
      ON product.slot = header.first_product_slot
      OR product.slot = (header.first_product_slot % 16) + 1
)
SELECT receipt_code, received_at, created_by, supplier_id, supplier_code, supplier_name,
       product_id, product_name, quantity, unit_cost, quantity * unit_cost AS line_total
FROM receipt_products;

DO $$
BEGIN
    IF (SELECT COUNT(DISTINCT receipt_code) FROM seed_report_receipt_lines) <> 16 THEN
        RAISE EXCEPTION 'Report seed could not resolve all 16 warehouse receipts.';
    END IF;
END $$;

INSERT INTO stock_receipts(
    receipt_code, supplier_id, supplier_code, supplier_name, received_at, status, total_cost, note, created_by
)
SELECT lines.receipt_code, lines.supplier_id, lines.supplier_code, lines.supplier_name,
       lines.received_at, 'POSTED', SUM(lines.line_total),
       'Phiếu nhập demo cho báo cáo thống kê theo quý.', lines.created_by
FROM seed_report_receipt_lines lines
WHERE NOT EXISTS (
    SELECT 1 FROM stock_receipts existing WHERE existing.receipt_code = lines.receipt_code
)
GROUP BY lines.receipt_code, lines.supplier_id, lines.supplier_code, lines.supplier_name,
         lines.received_at, lines.created_by;

INSERT INTO stock_receipt_items(receipt_id, product_id, product_name, quantity, unit_cost, line_total)
SELECT receipt.id, lines.product_id, lines.product_name, lines.quantity, lines.unit_cost, lines.line_total
FROM seed_report_receipt_lines lines
JOIN stock_receipts receipt ON receipt.receipt_code = lines.receipt_code
WHERE NOT EXISTS (
    SELECT 1 FROM stock_receipt_items existing
    WHERE existing.receipt_id = receipt.id AND existing.product_id = lines.product_id
);

WITH receipt_events AS (
    SELECT receipt.id AS receipt_id, receipt.received_at, receipt.created_by,
           item.product_id, SUM(item.quantity)::integer AS quantity
    FROM stock_receipts receipt
    JOIN stock_receipt_items item ON item.receipt_id = receipt.id
    WHERE receipt.receipt_code IN (SELECT DISTINCT receipt_code FROM seed_report_receipt_lines)
      AND NOT EXISTS (
          SELECT 1 FROM inventory_movements movement
          WHERE movement.movement_type = 'PRODUCT_RECEIPT'
            AND movement.reference_type = 'STOCK_RECEIPT'
            AND movement.reference_id = receipt.id
            AND movement.item_type = 'PRODUCT'
            AND movement.item_id = item.product_id
            AND movement.location = 'SELLABLE'
      )
    GROUP BY receipt.id, receipt.received_at, receipt.created_by, item.product_id
), product_additions AS (
    SELECT product_id, SUM(quantity)::integer AS quantity
    FROM receipt_events
    GROUP BY product_id
), updated_products AS (
    UPDATE products product
    SET quantity_remaining = product.quantity_remaining + addition.quantity,
        updated_at = now()
    FROM product_additions addition
    WHERE product.product_id = addition.product_id
    RETURNING product.product_id, product.quantity_remaining AS final_quantity
), receipt_movements AS (
    SELECT event.*, updated.final_quantity,
           COALESCE(
               SUM(event.quantity) OVER (
                   PARTITION BY event.product_id
                   ORDER BY event.received_at DESC, event.receipt_id DESC
                   ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
               ), 0
           )::integer AS later_quantity
    FROM receipt_events event
    JOIN updated_products updated ON updated.product_id = event.product_id
)
INSERT INTO inventory_movements(
    item_type, item_id, location, scope_id, quantity_delta, quantity_after,
    movement_type, reference_type, reference_id, actor_id, actor_name, actor_role, created_at
)
SELECT 'PRODUCT', event.product_id, 'SELLABLE', NULL, event.quantity,
       event.final_quantity - event.later_quantity, 'PRODUCT_RECEIPT', 'STOCK_RECEIPT', event.receipt_id,
       employee.customer_id, employee.full_name, employee.role, event.received_at
FROM receipt_movements event
JOIN customers employee ON employee.customer_id = event.created_by
ON CONFLICT DO NOTHING;

DO $$
DECLARE
    expected_sales integer;
    actual_sales integer;
    expected_receipt_lines integer;
    actual_receipt_movements integer;
    expected_sales_delta bigint;
    actual_sales_delta bigint;
    expected_receipt_delta bigint;
    actual_receipt_delta bigint;
BEGIN
    SELECT COUNT(*) INTO expected_sales
    FROM orders
    WHERE order_code BETWEEN 991100000001 AND 991100000048;
    SELECT COUNT(*) INTO actual_sales
    FROM inventory_movements movement
    JOIN orders ON orders.order_id = movement.reference_id
    WHERE movement.movement_type = 'SALE_RESERVATION'
      AND movement.reference_type = 'SEED_ORDER'
      AND movement.item_type = 'PRODUCT'
      AND movement.location = 'SELLABLE'
      AND orders.order_code BETWEEN 991100000001 AND 991100000048;
    SELECT -SUM(item.quantity)::bigint INTO expected_sales_delta
    FROM orders
    JOIN order_items item ON item.order_id = orders.order_id
    WHERE orders.order_code BETWEEN 991100000001 AND 991100000048;
    SELECT SUM(movement.quantity_delta)::bigint INTO actual_sales_delta
    FROM inventory_movements movement
    JOIN orders ON orders.order_id = movement.reference_id
    WHERE movement.movement_type = 'SALE_RESERVATION'
      AND movement.reference_type = 'SEED_ORDER'
      AND movement.item_type = 'PRODUCT'
      AND movement.location = 'SELLABLE'
      AND orders.order_code BETWEEN 991100000001 AND 991100000048;

    SELECT COUNT(*) INTO expected_receipt_lines
    FROM stock_receipt_items item
    JOIN stock_receipts receipt ON receipt.id = item.receipt_id
    WHERE receipt.receipt_code LIKE 'PNH-DEMO-2026-Q%-WH__';
    SELECT COUNT(*) INTO actual_receipt_movements
    FROM inventory_movements movement
    JOIN stock_receipts receipt ON receipt.id = movement.reference_id
    WHERE movement.movement_type = 'PRODUCT_RECEIPT'
      AND movement.reference_type = 'STOCK_RECEIPT'
      AND movement.item_type = 'PRODUCT'
      AND movement.location = 'SELLABLE'
      AND receipt.receipt_code LIKE 'PNH-DEMO-2026-Q%-WH__';
    SELECT SUM(item.quantity)::bigint INTO expected_receipt_delta
    FROM stock_receipt_items item
    JOIN stock_receipts receipt ON receipt.id = item.receipt_id
    WHERE receipt.receipt_code LIKE 'PNH-DEMO-2026-Q%-WH__';
    SELECT SUM(movement.quantity_delta)::bigint INTO actual_receipt_delta
    FROM inventory_movements movement
    JOIN stock_receipts receipt ON receipt.id = movement.reference_id
    WHERE movement.movement_type = 'PRODUCT_RECEIPT'
      AND movement.reference_type = 'STOCK_RECEIPT'
      AND movement.item_type = 'PRODUCT'
      AND movement.location = 'SELLABLE'
      AND receipt.receipt_code LIKE 'PNH-DEMO-2026-Q%-WH__';

    IF expected_sales <> actual_sales OR expected_sales_delta <> actual_sales_delta THEN
        RAISE EXCEPTION 'Seed sales and inventory movements do not reconcile.';
    END IF;
    IF expected_receipt_lines <> actual_receipt_movements
       OR expected_receipt_delta <> actual_receipt_delta THEN
        RAISE EXCEPTION 'Seed receipts and inventory movements do not reconcile.';
    END IF;
END $$;

SELECT COUNT(*) AS seeded_paid_orders
FROM orders
WHERE order_code BETWEEN 991100000001 AND 991100000048;

SELECT COUNT(DISTINCT receipt_code) AS seeded_posted_receipts
FROM stock_receipts
WHERE receipt_code LIKE 'PNH-DEMO-2026-Q%-WH__';

COMMIT;

-- ============================================================
-- รันต่อจาก mock_04_reviews.sql
-- Mock ระบบแต้ม การปลดล็อกรีวิว และร้านแลกแต้ม (SCRUM-259, SCRUM-261)
--
-- จำนวนแต้มยังไม่สรุป ใช้ค่าชั่วคราวตามกติกา "หลักร้อย, ได้:ใช้ = 2:1" (แก้ที่ cfg)
--   แต้มเริ่มต้น 100 | เขียนรีวิว +200 | ปลดล็อก 1 วิชา -100 | ของในร้านหลักสิบ (ราคาอยู่ที่ shop_items)
--
-- ทุกรีวิวใน mock_04 ได้แต้ม รวมรีวิวที่ hidden / deleted (Staff จัดการทีหลังไม่หักแต้มคืน)
--
-- ร้าน: ของ 9 ชิ้น (กรอบ 3, ป้าย 3, สีชื่อ 3) ตรงกับ Figma "Point Shop"
--   กรอบทองคำ 1,500 แต้ม แพงกว่าแต้มทุกคน → ทดสอบปุ่ม disabled
--
-- ผลลัพธ์ (balance):
--   69130500001 Phum     100  ได้แค่แต้มเริ่มต้น → ทดสอบปลดล็อกครั้งแรก (พอ 1 วิชาพอดี)
--   67130500003 Kan        0  ใช้แต้มเริ่มต้นปลดล็อก INT100 ไปแล้ว → ทดสอบแต้มไม่พอ
--   68130500002 Plaifah  660  4 รีวิว, ปลดล็อก GEN121 + INT130, มีป้าย "นักรีวิวตัวยง" (ใส่อยู่)
--   67130500004 Mint    1150  6 รีวิว, ปลดล็อก INT131, มีกรอบฟ้า planIT (ใส่อยู่) + ชื่อสีฟ้า (มีแต่ไม่ได้ใส่)
--   67130500005 Tham    1300  6 รีวิว (1 hidden, 1 deleted), ยังไม่เคยใช้แต้ม
-- staff/admin ไม่มีแต้ม
-- ============================================================

-- 0) shop_items: ของในร้าน
INSERT INTO shop_items (category, name_th, price, style_value) VALUES
  ('frame',      'กรอบฟ้า planIT',  30,   '#2563eb'),
  ('frame',      'กรอบส้มบางมด',    50,   '#f97316'),
  ('frame',      'กรอบทองคำ',       1500, '#ca8a04'),
  ('badge',      'นักรีวิวตัวยง',   40,   '#1d4ed8'),
  ('badge',      'สาย Data',        40,   '#047857'),
  ('badge',      'Night owl',       60,   '#6d28d9'),
  ('name_color', 'ชื่อสีฟ้า',        20,   '#2563eb'),
  ('name_color', 'ชื่อสีส้ม',        20,   '#ea580c'),
  ('name_color', 'ชื่อสีเขียว',      20,   '#059669');

-- 1) point_transactions: เรียงตามเวลาแล้วคำนวณ balance_after สะสมต่อ user
INSERT INTO point_transactions (user_id, amount, type, review_id, course_id, shop_item_id, balance_after, created_at)
WITH cfg AS (
  SELECT 100 AS signup_bonus, 200 AS earn_review, 100 AS unlock_cost
),
events AS (
  -- แต้มเริ่มต้นตอนสมัคร (ก่อนรีวิวแรก)
  SELECT u.user_id, cfg.signup_bonus AS amount, 'signup_bonus'::point_transaction_type AS type,
         NULL::int AS review_id, NULL::int AS course_id, NULL::int AS shop_item_id,
         CASE WHEN u.student_id LIKE '69%' THEN timestamp '2026-07-20 10:00'
              ELSE timestamp '2025-08-01 10:00' END AS created_at
  FROM users u CROSS JOIN cfg
  WHERE u.role = 'student'

  UNION ALL

  -- ได้แต้มหลังรีวิวผ่าน AI Scanner (5 นาทีหลังเขียน)
  SELECT r.user_id, cfg.earn_review, 'earn_review', r.review_id, NULL, NULL, r.created_at + interval '5 minutes'
  FROM reviews r CROSS JOIN cfg

  UNION ALL

  -- ใช้แต้มปลดล็อก (ปลดล็อกหลังวิชานั้นมีรีวิวแล้ว)
  SELECT u.user_id, -cfg.unlock_cost, 'spend_unlock', NULL, c.course_id, NULL, v.unlocked_at
  FROM (VALUES
    ('67130500003', 'INT100', timestamp '2026-01-10 19:00'),
    ('68130500002', 'GEN121', timestamp '2026-03-05 20:00'),
    ('67130500004', 'INT131', timestamp '2026-03-13 09:00'),
    ('68130500002', 'INT130', timestamp '2026-03-15 21:00')
  ) AS v(student_id, course_code, unlocked_at)
  JOIN users u ON u.student_id = v.student_id
  JOIN courses c ON c.course_code = v.course_code
  CROSS JOIN cfg

  UNION ALL

  -- ใช้แต้มแลกของในร้าน (ราคาจาก shop_items)
  SELECT u.user_id, -si.price, 'spend_shop', NULL, NULL, si.shop_item_id, v.bought_at
  FROM (VALUES
    ('67130500004', 'กรอบฟ้า planIT', timestamp '2026-07-25 20:40'),
    ('67130500004', 'ชื่อสีฟ้า',       timestamp '2026-07-25 20:41'),
    ('68130500002', 'นักรีวิวตัวยง',  timestamp '2026-07-28 19:00')
  ) AS v(student_id, item_name, bought_at)
  JOIN users u ON u.student_id = v.student_id
  JOIN shop_items si ON si.name_th = v.item_name
)
SELECT user_id, amount, type, review_id, course_id, shop_item_id,
       sum(amount) OVER (PARTITION BY user_id ORDER BY created_at ROWS UNBOUNDED PRECEDING),
       created_at
FROM events
ORDER BY created_at;

-- 2) review_unlocks: 1 แถวต่อ spend_unlock
INSERT INTO review_unlocks (user_id, course_id, point_transaction_id, created_at)
SELECT user_id, course_id, point_transaction_id, created_at
FROM point_transactions
WHERE type = 'spend_unlock';

-- 3) user_items: 1 แถวต่อ spend_shop, ใส่อยู่ = กรอบฟ้าของ Mint, ป้ายของ Plaifah
INSERT INTO user_items (user_id, shop_item_id, category, point_transaction_id, is_equipped, created_at)
SELECT t.user_id, t.shop_item_id, si.category, t.point_transaction_id,
       si.name_th IN ('กรอบฟ้า planIT', 'นักรีวิวตัวยง'), t.created_at
FROM point_transactions t
JOIN shop_items si ON si.shop_item_id = t.shop_item_id
WHERE t.type = 'spend_shop';

-- 4) user_points: ยอดล่าสุดของแต่ละ user
INSERT INTO user_points (user_id, balance, updated_at)
SELECT DISTINCT ON (user_id) user_id, balance_after, created_at
FROM point_transactions
ORDER BY user_id, created_at DESC, point_transaction_id DESC;

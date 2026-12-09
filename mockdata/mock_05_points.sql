-- ============================================================
-- รันต่อจาก mock_04_reviews.sql
-- Mock ระบบแต้มและการปลดล็อกรีวิว (SCRUM-259)
--
-- จำนวนแต้มยังไม่สรุป ใช้ค่าชั่วคราวตามกติกา "หลักร้อย, ได้:ใช้ = 2:1" (แก้ที่ cfg)
--   แต้มเริ่มต้น 100 | เขียนรีวิว +200 | ปลดล็อก 1 วิชา -100
--
-- ทุกรีวิวใน mock_04 ได้แต้ม รวมรีวิวที่ hidden (ซ่อนทีหลังไม่หักแต้มคืน)
--
-- ผลลัพธ์ (balance):
--   69130500001 Phum     100  ได้แค่แต้มเริ่มต้น → ทดสอบปลดล็อกครั้งแรก (พอ 1 วิชาพอดี)
--   67130500003 Kan        0  ใช้แต้มเริ่มต้นปลดล็อก INT100 ไปแล้ว → ทดสอบแต้มไม่พอ
--   68130500002 Plaifah  700  4 รีวิว, ปลดล็อก GEN121 + INT130
--   67130500004 Mint    1200  6 รีวิว, ปลดล็อก INT131
--   67130500005 Tham    1300  6 รีวิว (1 hidden), ยังไม่เคยปลดล็อก
-- staff/admin ไม่มีแต้ม
-- ============================================================

-- 1) point_transactions: เรียงตามเวลาแล้วคำนวณ balance_after สะสมต่อ user
INSERT INTO point_transactions (user_id, amount, type, review_id, course_id, balance_after, created_at)
WITH cfg AS (
  SELECT 100 AS signup_bonus, 200 AS earn_review, 100 AS unlock_cost
),
events AS (
  -- แต้มเริ่มต้นตอนสมัคร (ก่อนรีวิวแรก)
  SELECT u.user_id, cfg.signup_bonus AS amount, 'signup_bonus'::point_transaction_type AS type,
         NULL::int AS review_id, NULL::int AS course_id,
         CASE WHEN u.student_id LIKE '69%' THEN timestamp '2026-07-20 10:00'
              ELSE timestamp '2025-08-01 10:00' END AS created_at
  FROM users u CROSS JOIN cfg
  WHERE u.role = 'student'

  UNION ALL

  -- ได้แต้มหลังรีวิวผ่าน AI Scanner (5 นาทีหลังเขียน)
  SELECT r.user_id, cfg.earn_review, 'earn_review', r.review_id, NULL, r.created_at + interval '5 minutes'
  FROM reviews r CROSS JOIN cfg

  UNION ALL

  -- ใช้แต้มปลดล็อก (ปลดล็อกหลังวิชานั้นมีรีวิวแล้ว)
  SELECT u.user_id, -cfg.unlock_cost, 'spend_unlock', NULL, c.course_id, v.unlocked_at
  FROM (VALUES
    ('67130500003', 'INT100', timestamp '2026-01-10 19:00'),
    ('68130500002', 'GEN121', timestamp '2026-03-05 20:00'),
    ('67130500004', 'INT131', timestamp '2026-03-13 09:00'),
    ('68130500002', 'INT130', timestamp '2026-03-15 21:00')
  ) AS v(student_id, course_code, unlocked_at)
  JOIN users u ON u.student_id = v.student_id
  JOIN courses c ON c.course_code = v.course_code
  CROSS JOIN cfg
)
SELECT user_id, amount, type, review_id, course_id,
       sum(amount) OVER (PARTITION BY user_id ORDER BY created_at ROWS UNBOUNDED PRECEDING),
       created_at
FROM events
ORDER BY created_at;

-- 2) review_unlocks: 1 แถวต่อ spend_unlock
INSERT INTO review_unlocks (user_id, course_id, point_transaction_id, created_at)
SELECT user_id, course_id, point_transaction_id, created_at
FROM point_transactions
WHERE type = 'spend_unlock';

-- 3) user_points: ยอดล่าสุดของแต่ละ user
INSERT INTO user_points (user_id, balance, updated_at)
SELECT DISTINCT ON (user_id) user_id, balance_after, created_at
FROM point_transactions
ORDER BY user_id, created_at DESC, point_transaction_id DESC;

-- ============================================================
-- รันต่อจาก mock_05_points.sql
-- Mock AI Scanner (SCRUM-295 / SCRUM-296): review_scans + reviews.scan_attempts
--
-- แยกไฟล์จาก mock_04 เพราะ mock_05 ให้แต้ม earn_review กับทุกรีวิวในตาราง
-- รีวิว pending / flagged ยังไม่ผ่าน AI Scanner จึงต้องเพิ่มหลังแจกแต้มแล้ว (ไม่ได้แต้ม)
--
-- 1) รีวิวใหม่ 5 รีวิว (ไม่แสดงบนหน้าเว็บ):
--   pending  68130500002 INT140  scan_attempts 0  เพิ่งเขียน ยังไม่เคย scan
--   pending  67130500004 INT140  scan_attempts 1  scan ครั้งแรก error (timeout) → รอ retry job
--   flagged  67130500005 INT130  spam             โฆษณารับทำการบ้าน
--   flagged  67130500004 INT150  profanity        คำหยาบ
--   flagged  68130500002 INT131  personal_attack  ดูถูกคนอื่น
--   67130500003 (Kan) ยังไม่มีรีวิวเหมือนเดิม
--
-- 2) รีวิว approved ที่มี comment ใน mock_04 (13 รีวิว) ได้แถว pass ตอนได้แต้ม (+5 นาที)
--    รีวิวที่ไม่มี comment / hidden / deleted ไม่มีแถว scan (Staff จัดการเอง)
--
-- ผลรวม: reviews 21 (approved 14, pending 2, flagged 3, hidden 1, deleted 1)
--        review_scans 17 (pass 13, flag 3, error 1)
-- ไม่เก็บ prompt/response ดิบ — reason เป็นข้อความสั้นที่แสดงให้ผู้เขียน/Staff เห็นเท่านั้น
-- ============================================================

BEGIN;

-- 1) รีวิว pending / flagged (updated_at = created_at = ยังไม่เคยแก้)
INSERT INTO reviews (user_id, course_id, overall_rating, difficulty_rating, workload_rating, comment, status,
                     scan_attempts, created_at, updated_at)
SELECT u.user_id, c.course_id, v.overall, v.difficulty, v.workload, v.comment, v.status::review_status,
       v.attempts, v.written_at, v.written_at
FROM (VALUES
  ('68130500002', 'INT140', 4, 3, 3, 'คิดเป็นขั้นเป็นตอนขึ้นเยอะ โจทย์ท้ายบทช่วยได้มาก', 'pending', 0, timestamp '2026-08-12 09:30'),
  ('67130500004', 'INT140', 5, 2, 3, 'ปูพื้นฐานดี เหมาะกับคนเพิ่งเริ่มเขียนโปรแกรม', 'pending', 1, timestamp '2026-08-11 20:00'),
  ('67130500005', 'INT130', 5, 1, 1, 'รับทำการบ้าน INT130 ทุกบท ส่งไว ราคาเป็นกันเอง ทักไลน์มาเลย', 'flagged', 1, timestamp '2026-08-05 22:10'),
  ('67130500004', 'INT150', 2, 4, 5, 'lab ห่*มาก ทำไม่ทันเลยโว้ย เนื้อหาเยอะชิบ*', 'flagged', 1, timestamp '2026-08-06 23:45'),
  ('68130500002', 'INT131', 3, 3, 3, 'ใครรีวิวว่าวิชานี้ยากคือโง่เอง ไม่ต้องไปฟังพวกนั้น', 'flagged', 1, timestamp '2026-08-08 18:20')
) AS v(student_id, course_code, overall, difficulty, workload, comment, status, attempts, written_at)
JOIN users u ON u.student_id = v.student_id
JOIN courses c ON c.course_code = v.course_code
WHERE EXISTS (
  SELECT 1 FROM registrar_enrollments e
  WHERE e.student_id = v.student_id
    AND e.course_id = c.course_id
    AND e.status = 'registered'
    AND (e.academic_year, e.semester) < (2569, 1)
);

-- 2) review_scans ของรีวิวข้อ 1 (error 1 แถว, flag 3 แถว)
INSERT INTO review_scans (review_id, verdict, category, reason, model, latency_ms, created_at)
SELECT r.review_id, v.verdict, v.category, v.reason, 'claude-haiku-5-5', v.latency_ms, r.created_at + v.after
FROM (VALUES
  ('67130500004', 'INT140', 'error', 'scanner_error',   'AI ไม่ตอบภายในเวลาที่กำหนด (timeout)', 30000, interval '30 seconds'),
  ('67130500005', 'INT130', 'flag',  'spam',            'โฆษณาขายบริการ ไม่เกี่ยวกับรายวิชา',    1450,  interval '3 seconds'),
  ('67130500004', 'INT150', 'flag',  'profanity',       'มีคำหยาบ',                                1210,  interval '3 seconds'),
  ('68130500002', 'INT131', 'flag',  'personal_attack', 'ดูถูกผู้อื่น ไม่ได้รีวิวตัวรายวิชา',       1680,  interval '3 seconds')
) AS v(student_id, course_code, verdict, category, reason, latency_ms, after)
JOIN users u ON u.student_id = v.student_id
JOIN courses c ON c.course_code = v.course_code
JOIN reviews r ON r.user_id = u.user_id AND r.course_id = c.course_id;

-- 3) pass ของรีวิว approved ที่มี comment (เวลาเดียวกับ earn_review ใน mock_05)
INSERT INTO review_scans (review_id, verdict, model, latency_ms, created_at)
SELECT review_id, 'pass', 'claude-haiku-5-5', 800 + (review_id * 137) % 900, created_at + interval '5 minutes'
FROM reviews
WHERE status = 'approved' AND comment IS NOT NULL;

UPDATE reviews SET scan_attempts = 1
WHERE status = 'approved' AND comment IS NOT NULL;

COMMIT;

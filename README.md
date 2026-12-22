# Capstone-CS3-database
Repository นี้ทำหน้าที่จัดเก็บโครงสร้างฐานข้อมูล (Database Schema), SQL Scripts, และข้อมูลตัวอย่าง (Mockup) สำหรับระบบวางแผนการเรียนและรีวิวรายวิชา เทคโนโลยีสารสนเทศ (SIT KMUTT)

คำอธิบายตาราง ความสัมพันธ์ และเคส mock ทั้งหมด: [docs/SCHEMA.md](docs/SCHEMA.md)

## ลำดับการรัน (PostgreSQL, DB เปล่า)
1. `scripts/init.sql` — สร้างตาราง
2. `mockdata/mock.sql` — หลักสูตร IT 2567, รายวิชา, หมวด, tracks
3. `mockdata/mock_02_prerequisites_free_electives.sql` — วิชาเลือกเสรี + วิชาบังคับก่อน
4. `mockdata/mock_03_registrar_users_plans.sql` — mock ทะเบียน, users, study plans, เกรด
5. `mockdata/mock_04_reviews.sql` — รีวิวรายวิชา (16 รีวิว: approved 14, hidden 1, deleted 1) — 67130500003 ไม่มีรีวิว ใช้ทดสอบเขียนรีวิว
6. `mockdata/mock_05_points.sql` — แต้ม การปลดล็อกรีวิว และร้านแลกแต้ม (แต้มหลายระดับ 0–1300, ปลดล็อกแล้ว 4 วิชา, ของในร้าน 9 ชิ้น)
7. `mockdata/mock_06_ai_scanner.sql` — AI Scanner: รีวิว pending 2 + flagged 3 (ไม่ได้แต้ม) และประวัติ scan 17 แถว (`review_scans`)

เช็คว่าลงครบ: รัน `scripts/check.sql` ทั้งไฟล์ ได้ตารางเดียว ทุกแถวต้องเป็น ✅

## ล้าง DB แล้วรันใหม่
```sql
DROP SCHEMA public CASCADE;
CREATE SCHEMA public AUTHORIZATION planit;
```
(หยุด backend ก่อน ไม่งั้นอาจติด lock)

## Login ด้วยบัญชีจริงแล้วให้มีข้อมูลทะเบียน
Backend ดึง `student_id` จากอีเมล แล้วหาใน `registrar_students` — copy ข้อมูลทะเบียนของนักศึกษา mock ให้รหัสตัวเอง:
```sql
SELECT mock_clone_student('67130500004', '<รหัสนักศึกษาของเรา>');
```

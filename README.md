# Capstone-CS3-database
Repository นี้ทำหน้าที่จัดเก็บโครงสร้างฐานข้อมูล (Database Schema), SQL Scripts, และข้อมูลตัวอย่าง (Mockup) สำหรับระบบวางแผนการเรียนและรีวิวรายวิชา เทคโนโลยีสารสนเทศ (SIT KMUTT)

คำอธิบายตาราง ความสัมพันธ์ และเคส mock ทั้งหมด: [docs/SCHEMA.md](docs/SCHEMA.md)

## หลักการ: schema มีที่เดียวคือ `scripts/init.sql`
- ตาราง, enum, index, constraint ทุกอย่างสร้างจาก `scripts/init.sql` เท่านั้น แก้ schema = แก้ `init.sql` และไฟล์ mock ตรงๆ (ไม่มีไฟล์ migration แยก)
- **backend ห้ามสร้างหรือแก้ schema เอง** — ใช้ `spring.jpa.hibernate.ddl-auto=validate` เสมอ

## ลำดับการรัน (PostgreSQL, DB เปล่า)
1. `scripts/init.sql` — สร้างตาราง
2. `mockdata/mock.sql` — หลักสูตร IT 2567, รายวิชา, หมวด, tracks
3. `mockdata/mock_02_prerequisites_free_electives.sql` — วิชาเลือกเสรี + วิชาบังคับก่อน
4. `mockdata/mock_03_registrar_users_plans.sql` — mock ทะเบียน, users, study plans, เกรด
5. `mockdata/mock_04_reviews.sql` — รีวิวรายวิชา (16 รีวิว: approved 14, hidden 1, deleted 1) — 67130500003 ไม่มีรีวิว ใช้ทดสอบเขียนรีวิว
6. `mockdata/mock_05_points.sql` — แต้ม การปลดล็อกรีวิว และร้านแลกแต้ม (แต้มหลายระดับ 0–1300, ปลดล็อกแล้ว 4 วิชา, ของในร้าน 9 ชิ้น)
7. `mockdata/mock_06_ai_scanner.sql` — AI Scanner: รีวิว pending 2 + flagged 3 (ไม่ได้แต้ม) และประวัติ scan 17 แถว (`review_scans`)

เช็คว่าลงครบ: รัน `scripts/check.sql` ทั้งไฟล์ ได้ตารางเดียว ทุกแถวต้องเป็น ✅

## ล้าง DB แล้วรันใหม่ (ทุกครั้งที่ pull แล้ว init.sql หรือ mock เปลี่ยน)
`init.sql` ล้าง schema `public` เดิมทั้งหมดให้เองก่อนสร้างใหม่ (ตาราง, enum, index) → **ไม่ต้อง DROP เอง แค่ `git pull` แล้วรันตามลำดับข้างบนใหม่ทั้งหมด**
- หยุด backend ก่อน ไม่งั้นอาจติด lock
- รันด้วย user เดียวกับที่ backend ใช้ (schema ใหม่จะเป็นของ user ที่รัน init.sql)
- ข้อมูลใน DB เครื่องเราหายหมด รวมถึง `mock_clone_student` ที่เคยทำไว้ ต้องทำใหม่

## Login ด้วยบัญชีจริงแล้วให้มีข้อมูลทะเบียน
Backend ดึง `student_id` จากอีเมล แล้วหาใน `registrar_students` — copy ข้อมูลทะเบียนของนักศึกษา mock ให้รหัสตัวเอง:
```sql
SELECT mock_clone_student('67130500004', '<รหัสนักศึกษาของเรา>');
```

## เจอ error แบบนี้ = DB ในเครื่องสร้างจาก init.sql เวอร์ชันเก่า
แก้: `git pull` repo นี้ แล้วรัน init.sql + mock ตามลำดับใหม่ทั้งหมด
- `invalid input value for enum ...` (เช่น backend ส่ง `approved` แต่ DB ยังเป็น enum เก่า `visible, hidden`)
- `column ... does not exist` / `relation ... does not exist`
- backend start ไม่ขึ้นด้วย `Schema-validation: missing column / missing table`
- API ตอบ 409 / 500 ทั้งที่โค้ดไม่ได้แก้ → ดู log backend ถ้ามี error จาก SQL ให้ลองข้อนี้ก่อน

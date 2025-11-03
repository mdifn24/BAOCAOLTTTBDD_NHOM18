-- Migration: Thêm cột `phone` vào bảng `showrooms`
-- LƯU Ý: Hãy export / backup database trước khi chạy migration.

-- Nếu bạn dùng phpMyAdmin: mở database `car_selling` -> tab SQL -> dán nội dung này -> chạy.

-- Thêm cột phone (nếu chưa có)
ALTER TABLE `showrooms`
  ADD COLUMN `phone` VARCHAR(20) DEFAULT '';

-- Tùy chọn: cập nhật phone cho bản ghi mẫu (bỏ comment nếu muốn)
-- UPDATE `showrooms` SET `phone` = '0901234567' WHERE id = 1;
-- UPDATE `showrooms` SET `phone` = '0909876543' WHERE id = 2;
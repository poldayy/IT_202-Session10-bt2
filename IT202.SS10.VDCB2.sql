-- [Vận dụng cơ bản 2] TỐI ƯU HIỆU NĂNG TIẾP NHẬN BỆNH NHÂN

-- PHẦN 1: TẠO BẢNG VÀ DỮ LIỆU GIẢ LẬP (500.000 dòng)

DROP TABLE IF EXISTS Patients;

CREATE TABLE Patients (
    ID        INT AUTO_INCREMENT PRIMARY KEY,
    Full_Name VARCHAR(100),
    Phone     VARCHAR(15),
    Age       INT,
    Address   VARCHAR(200)
);

DELIMITER //
CREATE PROCEDURE SeedPatients()
BEGIN
    DECLARE i INT DEFAULT 1;
    WHILE i <= 500000 DO
        INSERT INTO Patients (Full_Name, Phone, Age, Address)
        VALUES (
            CONCAT('Patient_', i),
            CONCAT('09', FLOOR(RAND() * 100000000)),
            FLOOR(RAND() * 80) + 1,
            'Ho Chi Minh City'
        );
        SET i = i + 1;
    END WHILE;
END //
DELIMITER ;

CALL SeedPatients();

-- PHẦN 2: ĐO TỐC ĐỘ TRUY VẤN TRƯỚC KHI TẠO INDEX

-- Bật profiling để đo thời gian
SET profiling = 1;

-- Truy vấn tìm theo Phone TRƯỚC khi có Index
SELECT * FROM Patients WHERE Phone = '0912345678';

-- Xem kế hoạch thực thi (full table scan - type: ALL)
EXPLAIN SELECT * FROM Patients WHERE Phone = '0912345678';

-- Xem thời gian thực thi
SHOW PROFILES;

-- PHẦN 3: TẠO INDEX TRÊN CỘT Phone

CREATE INDEX idx_phone ON Patients(Phone);

-- PHẦN 4: ĐO TỐC ĐỘ TRUY VẤN SAU KHI TẠO INDEX

SET profiling = 1;

-- Truy vấn tìm theo Phone SAU khi có Index
SELECT * FROM Patients WHERE Phone = '0912345678';

-- Xem kế hoạch thực thi (dùng index - type: ref)
EXPLAIN SELECT * FROM Patients WHERE Phone = '0912345678';

-- Xem thời gian thực thi
SHOW PROFILES;

-- PHẦN 5: ĐO TỐC ĐỘ GHI - INSERT 1.000 DÒNG
-- (So sánh: có Index vs không có Index)

-- --- 5A: INSERT 1.000 dòng KHI CÓ INDEX ---
SET profiling = 1;

DELIMITER //
CREATE PROCEDURE InsertWithIndex()
BEGIN
    DECLARE i INT DEFAULT 1;
    WHILE i <= 1000 DO
        INSERT INTO Patients (Full_Name, Phone, Age, Address)
        VALUES (
            CONCAT('NewPatient_', i),
            CONCAT('08', FLOOR(RAND() * 100000000)),
            FLOOR(RAND() * 80) + 1,
            'Ho Chi Minh City'
        );
        SET i = i + 1;
    END WHILE;
END //
DELIMITER ;

CALL InsertWithIndex();
SHOW PROFILES;


-- --- 5B: Xóa Index, sau đó INSERT 1.000 dòng KHI KHÔNG CÓ INDEX ---
DROP INDEX idx_phone ON Patients;

SET profiling = 1;

DELIMITER //
CREATE PROCEDURE InsertWithoutIndex()
BEGIN
    DECLARE i INT DEFAULT 1;
    WHILE i <= 1000 DO
        INSERT INTO Patients (Full_Name, Phone, Age, Address)
        VALUES (
            CONCAT('TestPatient_', i),
            CONCAT('07', FLOOR(RAND() * 100000000)),
            FLOOR(RAND() * 80) + 1,
            'Ho Chi Minh City'
        );
        SET i = i + 1;
    END WHILE;
END //
DELIMITER ;

CALL InsertWithoutIndex();
SHOW PROFILES;

-- PHẦN 6: TỔNG HỢP BÁO CÁO - NHẬN XÉT "ĐÁNH ĐỔI" TÀI NGUYÊN
/*
  KẾT QUẢ DỰ KIẾN:
  ┌──────────────────────┬─────────────────────┬─────────────────────┐
  │ Thao tác             │ Không có Index      │ Có Index            │
  ├──────────────────────┼─────────────────────┼─────────────────────┤
  │ SELECT theo Phone    │ ~3s (Full Scan)     │ <0.01s (Index Scan) │
  │ EXPLAIN type         │ ALL                 │ ref                 │
  │ INSERT 1.000 dòng    │ Nhanh hơn ~10-20%  │ Chậm hơn ~10-20%   │
  └──────────────────────┴─────────────────────┴─────────────────────┘

  NHẬN XÉT "ĐÁNH ĐỔI":
  - Index giúp SELECT nhanh hơn đáng kể (từ vài giây xuống milliseconds),
    rất phù hợp cho hệ thống tra cứu bệnh nhân tần suất cao.
  - Tuy nhiên, mỗi lần INSERT/UPDATE, hệ thống phải cập nhật lại cây B-Tree
    của Index, khiến thao tác ghi chậm hơn một chút.
  - Kết luận: Với bài toán tiếp nhận bệnh nhân (đọc nhiều, ghi ít hơn),
    việc đánh Index trên cột Phone là HOÀN TOÀN HỢP LÝ.
*/
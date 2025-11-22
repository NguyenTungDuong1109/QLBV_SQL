-- FULL SCRIPT: QUẢN LÝ BỆNH VIỆN (DATABASE + DATA + STORED PROCEDURES)
-- PHẦN 1: TẠO DATABASE & DỮ LIỆU
IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = 'QuanLyBenhVien')
BEGIN
    EXEC('CREATE DATABASE QuanLyBenhVien');
END
GO
USE QuanLyBenhVien;
GO

-- Xóa bảng theo thứ tự khóa ngoại
BEGIN TRY DROP TABLE HoaDon; END TRY BEGIN CATCH END CATCH;
BEGIN TRY DROP TABLE LichKham; END TRY BEGIN CATCH END CATCH;
BEGIN TRY DROP TABLE BacSi; END TRY BEGIN CATCH END CATCH;
BEGIN TRY DROP TABLE BenhNhan; END TRY BEGIN CATCH END CATCH;
BEGIN TRY DROP TABLE Khoa; END TRY BEGIN CATCH END CATCH;
GO

CREATE TABLE Khoa (
    MaKhoa INT PRIMARY KEY,
    TenKhoa NVARCHAR(100)
);

CREATE TABLE BenhNhan (
    MaBenhNhan INT PRIMARY KEY,
    TenBenhNhan NVARCHAR(100),
    NgaySinh DATE,
    GioiTinh NVARCHAR(10),
    DiaChi NVARCHAR(200),
    SoDienThoai NVARCHAR(20)
);

CREATE TABLE BacSi (
    MaBacSi INT PRIMARY KEY,
    TenBacSi NVARCHAR(100),
    KhoaID INT,
    ChuyenKhoa NVARCHAR(100),
    FOREIGN KEY (KhoaID) REFERENCES Khoa(MaKhoa)
);

CREATE TABLE LichKham (
    MaLichKham INT PRIMARY KEY,
    MaBacSi INT,
    MaBenhNhan INT,
    NgayKham DATE,
    ThoiGianKham NVARCHAR(50),
    FOREIGN KEY (MaBacSi) REFERENCES BacSi(MaBacSi),
    FOREIGN KEY (MaBenhNhan) REFERENCES BenhNhan(MaBenhNhan)
);

CREATE TABLE HoaDon (
    MaHoaDon INT PRIMARY KEY,
    MaBenhNhan INT,
    NgayLapHoaDon DATE,
    TongTien DECIMAL(18,2),
    FOREIGN KEY (MaBenhNhan) REFERENCES BenhNhan(MaBenhNhan)
);
GO

-- Dữ liệu mẫu
INSERT INTO Khoa VALUES
(1, N'Nội tổng hợp'),
(2, N'Ngoại thần kinh'),
(3, N'Nhi khoa');

INSERT INTO BenhNhan VALUES
(101, N'Nguyễn Tùng Dương', '1990-05-12', N'Nam', N'Hà Nội', '0912345678'), 
(102, N'Trần Văn Việt', '1985-09-23', N'NAM', N'Hải Phòng', '0987654321'),      
(103, N'Ngô Văn Nguyên', '2000-12-02', N'Nam', N'Nam Định', '0978123456');     

INSERT INTO BacSi VALUES
(201, N'Nguyễn Ngọc Ân', 1, N'Nội khoa'),  
(202, N'Lê Bảo Châu', 2, N'Ngoại thần kinh'),    
(203, N'Đậu Hải Phong', 3, N'Nhi khoa'); 

INSERT INTO LichKham VALUES
(301, 201, 101, '2025-11-10', N'08:30'),
(302, 202, 102, '2025-11-11', N'09:00'),
(303, 203, 103, '2025-11-12', N'10:15');

INSERT INTO HoaDon VALUES
(401, 101, '2025-11-10', 500000),
(402, 102, '2025-11-11', 750000),
(403, 103, '2025-11-12', 300000);
GO

-- PHẦN 2: STORE THÊM LỊCH KHÁM + UPDATE BỆNH NHÂN
IF OBJECT_ID('SP_ThemLichKhamVaCapNhatBenhNhan', 'P') IS NOT NULL
    DROP PROCEDURE SP_ThemLichKhamVaCapNhatBenhNhan;
GO

CREATE PROCEDURE SP_ThemLichKhamVaCapNhatBenhNhan
    @MaBacSi INT,
    @MaBenhNhan INT,
    @NgayKham DATE,
    @ThoiGianKham NVARCHAR(50),
    @SdtMoi NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM BenhNhan WHERE MaBenhNhan = @MaBenhNhan)
        THROW 50001, N'Mã bệnh nhân không tồn tại', 1;

    IF NOT EXISTS (SELECT 1 FROM BacSi WHERE MaBacSi = @MaBacSi)
        THROW 50002, N'Mã bác sĩ không tồn tại', 1;

    IF @NgayKham < CAST(GETDATE() AS DATE)
        THROW 50003, N'Ngày khám không được là quá khứ', 1;

    DECLARE @MaLichKhamMoi INT;
    SELECT @MaLichKhamMoi = ISNULL(MAX(MaLichKham), 300) + 1 FROM LichKham;

    BEGIN TRANSACTION
    BEGIN TRY
        INSERT INTO LichKham VALUES (@MaLichKhamMoi, @MaBacSi, @MaBenhNhan, @NgayKham, @ThoiGianKham);

        IF @SdtMoi IS NOT NULL AND LTRIM(RTRIM(@SdtMoi)) <> ''
            UPDATE BenhNhan SET SoDienThoai = @SdtMoi WHERE MaBenhNhan = @MaBenhNhan;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END
GO
-- PHẦN 3: STORE BỔ SUNG
-- 1. Thêm bệnh nhân
IF OBJECT_ID('SP_ThemBenhNhan', 'P') IS NOT NULL
    DROP PROCEDURE SP_ThemBenhNhan;
GO

CREATE PROCEDURE SP_ThemBenhNhan
    @MaBenhNhan INT,
    @TenBenhNhan NVARCHAR(100),
    @NgaySinh DATE,
    @GioiTinh NVARCHAR(10),
    @DiaChi NVARCHAR(200),
    @SoDienThoai NVARCHAR(20)
AS
BEGIN
    IF EXISTS (SELECT 1 FROM BenhNhan WHERE MaBenhNhan = @MaBenhNhan)
        THROW 51001, N'Mã bệnh nhân đã tồn tại', 1;

    INSERT INTO BenhNhan VALUES (@MaBenhNhan, @TenBenhNhan, @NgaySinh, @GioiTinh, @DiaChi, @SoDienThoai);
END
GO

-- 2. Tạo hóa đơn
IF OBJECT_ID('SP_TaoHoaDon', 'P') IS NOT NULL
    DROP PROCEDURE SP_TaoHoaDon;
GO

CREATE PROCEDURE SP_TaoHoaDon
    @MaHoaDon INT,
    @MaBenhNhan INT,
    @TongTien DECIMAL(18,2)
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM BenhNhan WHERE MaBenhNhan = @MaBenhNhan)
        THROW 52001, N'Bệnh nhân không tồn tại', 1;

    INSERT INTO HoaDon VALUES (@MaHoaDon, @MaBenhNhan, GETDATE(), @TongTien);
END
GO

-- 3. Thống kê tổng tiền bệnh nhân
IF OBJECT_ID('SP_ThongKeTienBenhNhan', 'P') IS NOT NULL
    DROP PROCEDURE SP_ThongKeTienBenhNhan;
GO

CREATE PROCEDURE SP_ThongKeTienBenhNhan
AS
BEGIN
    SELECT 
        BN.MaBenhNhan,
        BN.TenBenhNhan,
        SUM(HD.TongTien) AS TongTienDaThanhToan
    FROM BenhNhan BN
    LEFT JOIN HoaDon HD ON BN.MaBenhNhan = HD.MaBenhNhan
    GROUP BY BN.MaBenhNhan, BN.TenBenhNhan;
END
GO

-- PHẦN 4: VIEW CHI TIẾT LỊCH KHÁM
IF OBJECT_ID('VW_ChiTietLichKham', 'V') IS NOT NULL
    DROP VIEW VW_ChiTietLichKham;
GO

SELECT 
    LK.MaLichKham,
    LK.NgayKham,
    LK.ThoiGianKham,
    BN.TenBenhNhan,
    BN.SoDienThoai,
    BS.TenBacSi,
    K.TenKhoa
FROM LichKham LK
JOIN BenhNhan BN ON LK.MaBenhNhan = BN.MaBenhNhan
JOIN BacSi BS ON LK.MaBacSi = BS.MaBacSi
JOIN Khoa K ON BS.KhoaID = K.MaKhoa;
GO
SELECT 
    N'2. Lịch khám mới nhất đã được thêm' AS KetQua,
    * FROM LichKham 
WHERE MaBenhNhan = 102 
ORDER BY MaLichKham DESC;

GO
SELECT 
    LK.MaLichKham,
    LK.NgayKham,
    LK.ThoiGianKham,
    BN.TenBenhNhan,
    BN.SoDienThoai AS SdtBenhNhan,
    BS.TenBacSi,
    K.TenKhoa
FROM 
    LichKham LK
INNER JOIN 
    BenhNhan BN ON LK.MaBenhNhan = BN.MaBenhNhan
INNER JOIN 
    BacSi BS ON LK.MaBacSi = BS.MaBacSi
INNER JOIN 
    Khoa K ON BS.KhoaID = K.MaKhoa;
GO


-- ============================
-- PHẦN 5: TEST
-- ============================
EXEC SP_ThemBenhNhan 104, N'Phạm Văn Long', '1998-03-15', N'Nam', N'Hà Nội', '0901234567';
EXEC SP_TaoHoaDon 405, 101, 1200000;
EXEC SP_ThongKeTienBenhNhan;
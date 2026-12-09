/* =====================================================================
   01_kesif.sql
   Amaç: Veri setini tanımak, kapsamı ve eksik verileri görmek.
   ===================================================================== */

USE Northwind;
GO

-- Tablolar ve satır sayıları
SELECT t.name AS tablo_adi,
       SUM(p.rows) AS satir_sayisi
FROM sys.tables AS t
INNER JOIN sys.partitions AS p ON t.object_id = p.object_id
WHERE p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY satir_sayisi DESC;

-- Siparişlerin kapsadığı tarih aralığı
SELECT MIN(OrderDate) AS ilk_siparis,
       MAX(OrderDate) AS son_siparis
FROM Orders;

-- Müşteri, ürün ve ülke sayısı
SELECT
    (SELECT COUNT(*)                FROM Customers) AS toplam_musteri,
    (SELECT COUNT(*)                FROM Products)  AS toplam_urun,
    (SELECT COUNT(DISTINCT Country) FROM Customers) AS toplam_ulke;

-- Eksik veri kontrolü
SELECT
    (SELECT COUNT(*) FROM Orders    WHERE ShippedDate IS NULL) AS kargolanmayan_siparis_sayisi,
    (SELECT COUNT(*) FROM Customers WHERE Region      IS NULL) AS bolgesi_bos_olan_musteri;

-- Toplam satış tutarı 
SELECT ROUND(SUM(UnitPrice * Quantity * (1 - Discount)), 2) AS toplam_satis_tutari
FROM [Order Details];

-- Temel sayılar 
SELECT
    (SELECT COUNT(*) FROM Orders)          AS siparis_sayisi,
    (SELECT COUNT(*) FROM [Order Details]) AS siparis_kalemi_sayisi;

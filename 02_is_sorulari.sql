/* =====================================================================
   02_is_sorulari.sql
   Temel iş soruları (satış, müşteri, ürün, çalışan, kargo)
   ===================================================================== */

USE Northwind;
GO

-- En çok gelir getiren ilk 10 ürün
SELECT TOP 10
       p.ProductName,
       ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS gelir
FROM [Order Details] od
INNER JOIN Products p ON p.ProductID = od.ProductID
GROUP BY p.ProductID, p.ProductName
ORDER BY gelir DESC;

-- En çok gelir getiren ilk 10 müşteri (şirket, ülke, sipariş sayısı, gelir)
SELECT TOP 10
       c.CustomerID,
       c.CompanyName,
       c.Country,
       COUNT(DISTINCT o.OrderID) AS siparis_sayisi,
       ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS toplam_gelir
FROM Customers c
INNER JOIN Orders o          ON o.CustomerID = c.CustomerID
INNER JOIN [Order Details] od ON od.OrderID   = o.OrderID
GROUP BY c.CustomerID, c.CompanyName, c.Country
ORDER BY toplam_gelir DESC;

-- Ülke bazında gelir ve toplam gelirdeki yüzde pay
WITH ulke_gelir AS (
    SELECT c.Country AS ulke,
           ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS gelir
    FROM [Order Details] od
    INNER JOIN Orders o    ON o.OrderID    = od.OrderID
    INNER JOIN Customers c ON c.CustomerID = o.CustomerID
    GROUP BY c.Country
)
SELECT ulke,
       gelir,
       ROUND(gelir * 100.0 / SUM(gelir) OVER (), 2) AS yuzde_pay
FROM ulke_gelir
ORDER BY gelir DESC;

-- Aylık gelir (yıl-ay sırasıyla)
SELECT FORMAT(o.OrderDate, 'yyyy-MM') AS ay,
       ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS aylik_gelir
FROM Orders o
INNER JOIN [Order Details] od ON od.OrderID = o.OrderID
GROUP BY FORMAT(o.OrderDate, 'yyyy-MM')
ORDER BY ay;

-- Çalışan performansı (sipariş sayısı ve gelir)
SELECT e.EmployeeID,
       e.FirstName + ' ' + e.LastName AS calisan,
       COUNT(DISTINCT o.OrderID) AS siparis_sayisi,
       ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS toplam_gelir
FROM Employees e
INNER JOIN Orders o           ON o.EmployeeID = e.EmployeeID
INNER JOIN [Order Details] od ON od.OrderID   = o.OrderID
GROUP BY e.EmployeeID, e.FirstName, e.LastName
ORDER BY toplam_gelir DESC;

-- Kategori bazında gelir
SELECT c.CategoryID,
       c.CategoryName,
       ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS gelir
FROM Categories c
INNER JOIN Products p         ON p.CategoryID = c.CategoryID
INNER JOIN [Order Details] od ON od.ProductID = p.ProductID
GROUP BY c.CategoryID, c.CategoryName
ORDER BY gelir DESC;

-- Ortalama sipariş tutarı ve müşteri başına ortalama sipariş sayısı
WITH siparis_tutari AS (
    SELECT od.OrderID,
           SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS tutar
    FROM [Order Details] od
    GROUP BY od.OrderID
),
musteri_siparis AS (
    SELECT c.CustomerID,
           COUNT(o.OrderID) AS siparis_sayisi
    FROM Customers c
    LEFT JOIN Orders o ON o.CustomerID = c.CustomerID
    GROUP BY c.CustomerID
)
SELECT
    (SELECT ROUND(AVG(tutar), 2) FROM siparis_tutari) AS siparis_basina_ort_gelir,
    (SELECT ROUND(AVG(CAST(siparis_sayisi AS float)), 2)
       FROM musteri_siparis)                          AS musteri_basina_ort_siparis_tum_musteriler,
    (SELECT ROUND(AVG(CAST(siparis_sayisi AS float)), 2)
       FROM musteri_siparis WHERE siparis_sayisi > 0) AS musteri_basina_ort_siparis_siparisi_olanlar;

--Geç kargolanan siparişler 
SELECT
    SUM(CASE WHEN ShippedDate > RequiredDate THEN 1 ELSE 0 END) AS gec_kargolanan_siparis,
    COUNT(*)            AS toplam_siparis,
    COUNT(ShippedDate)  AS kargolanan_siparis,
    ROUND(100.0 * SUM(CASE WHEN ShippedDate > RequiredDate THEN 1 ELSE 0 END)
          / COUNT(*), 2)           AS yuzde_tum_siparisler,
    ROUND(100.0 * SUM(CASE WHEN ShippedDate > RequiredDate THEN 1 ELSE 0 END)
          / COUNT(ShippedDate), 2) AS yuzde_kargolananlar
FROM Orders;

-- Hiç sipariş vermemiş müşteriler
SELECT c.CustomerID, c.CompanyName
FROM Customers c
WHERE NOT EXISTS (SELECT 1 FROM Orders o WHERE o.CustomerID = c.CustomerID);

-- Kargo şirketi bazında siparişten kargolamaya geçen ortalama gün
SELECT s.CompanyName AS kargo_sirketi,
       ROUND(AVG(CAST(DATEDIFF(DAY, o.OrderDate, o.ShippedDate) AS float)), 2) AS ort_kargolama_suresi_gun
FROM Shippers s
INNER JOIN Orders o ON o.ShipVia = s.ShipperID
WHERE o.ShippedDate IS NOT NULL
GROUP BY s.ShipperID, s.CompanyName
ORDER BY ort_kargolama_suresi_gun;

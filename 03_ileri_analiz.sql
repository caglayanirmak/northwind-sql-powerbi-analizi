/* =====================================================================
   03_ileri_analiz.sql
   Northwind - İleri analizler (window fonksiyonları, CTE, segmentasyon)
   ===================================================================== */

USE Northwind;
GO

-- Her ülkenin gelire göre en iyi müşterisi
WITH musteri_gelir AS (
    SELECT c.CustomerID, c.CompanyName, c.Country,
           ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS toplam_gelir
    FROM Customers c
    INNER JOIN Orders o           ON o.CustomerID = c.CustomerID
    INNER JOIN [Order Details] od ON od.OrderID   = o.OrderID
    GROUP BY c.CustomerID, c.CompanyName, c.Country
),
ulke_sirali AS (
    SELECT *,
           RANK() OVER (PARTITION BY Country ORDER BY toplam_gelir DESC) AS sira
    FROM musteri_gelir
)
SELECT Country, CustomerID, CompanyName, toplam_gelir
FROM ulke_sirali
WHERE sira = 1
ORDER BY toplam_gelir DESC;

-- Aylık gelir ve bir önceki aya göre yüzde değişim
WITH aylik AS (
    SELECT FORMAT(o.OrderDate, 'yyyy-MM') AS ay,
           ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS gelir
    FROM Orders o
    INNER JOIN [Order Details] od ON od.OrderID = o.OrderID
    GROUP BY FORMAT(o.OrderDate, 'yyyy-MM')
)
SELECT ay,
       gelir,
       LAG(gelir) OVER (ORDER BY ay) AS onceki_ay_gelir,
       ROUND((gelir - LAG(gelir) OVER (ORDER BY ay)) * 100.0
             / NULLIF(LAG(gelir) OVER (ORDER BY ay), 0), 2) AS yuzde_degisim
FROM aylik
ORDER BY ay;

-- Aylık gelirin kümülatif toplamı 
WITH aylik AS (
    SELECT FORMAT(o.OrderDate, 'yyyy-MM') AS ay,
           ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS gelir
    FROM Orders o
    INNER JOIN [Order Details] od ON od.OrderID = o.OrderID
    GROUP BY FORMAT(o.OrderDate, 'yyyy-MM')
)
SELECT ay,
       gelir,
       SUM(gelir) OVER (ORDER BY ay ROWS UNBOUNDED PRECEDING) AS kumulatif_gelir
FROM aylik
ORDER BY ay;

-- Kategorilerin toplam gelirdeki yüzde payı
WITH kategori_gelir AS (
    SELECT c.CategoryID, c.CategoryName,
           ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS gelir
    FROM Categories c
    INNER JOIN Products p         ON p.CategoryID = c.CategoryID
    INNER JOIN [Order Details] od ON od.ProductID = p.ProductID
    GROUP BY c.CategoryID, c.CategoryName
)
SELECT CategoryName,
       gelir,
       ROUND(gelir * 100.0 / SUM(gelir) OVER (), 2) AS yuzde_pay
FROM kategori_gelir
ORDER BY gelir DESC;

-- Her kategorinin en çok gelir getiren ürünü
WITH urun_gelir AS (
    SELECT c.CategoryID, c.CategoryName, p.ProductID, p.ProductName,
           ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS urun_geliri
    FROM Products p
    INNER JOIN Categories c       ON c.CategoryID = p.CategoryID
    INNER JOIN [Order Details] od ON od.ProductID = p.ProductID
    GROUP BY c.CategoryID, c.CategoryName, p.ProductID, p.ProductName
),
kategori_sirali AS (
    SELECT *,
           RANK() OVER (PARTITION BY CategoryID ORDER BY urun_geliri DESC) AS sira
    FROM urun_gelir
)
SELECT CategoryName, ProductName, urun_geliri
FROM kategori_sirali
WHERE sira = 1
ORDER BY urun_geliri DESC;

-- Müşteri segmentasyonu: gelire göre 4 dilim (1 = en değerli)
WITH musteri_harcama AS (
    SELECT o.CustomerID,
           SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS gelir
    FROM Orders o
    INNER JOIN [Order Details] od ON od.OrderID = o.OrderID
    GROUP BY o.CustomerID
),
dilimli AS (
    SELECT CustomerID, gelir,
           NTILE(4) OVER (ORDER BY gelir DESC) AS dilim
    FROM musteri_harcama
)
SELECT dilim,
       COUNT(*) AS musteri_sayisi,
       ROUND(SUM(gelir), 2) AS dilim_geliri,
       ROUND(SUM(gelir) * 100.0 / SUM(SUM(gelir)) OVER (), 2) AS yuzde_pay
FROM dilimli
GROUP BY dilim
ORDER BY dilim;

-- Müşteri sadakati: sipariş sayısına göre segmentler
WITH musteri_siparis AS (
    SELECT c.CustomerID,
           COUNT(DISTINCT o.OrderID) AS siparis_sayisi
    FROM Customers c
    LEFT JOIN Orders o ON o.CustomerID = c.CustomerID
    GROUP BY c.CustomerID
),
segmentli AS (
    SELECT CustomerID,
           CASE WHEN siparis_sayisi = 0  THEN 0
                WHEN siparis_sayisi = 1  THEN 1
                WHEN siparis_sayisi <= 5 THEN 2
                WHEN siparis_sayisi <= 10 THEN 3
                ELSE 4 END AS segment_no
    FROM musteri_siparis
)
SELECT CASE segment_no
           WHEN 0 THEN '0 siparis'
           WHEN 1 THEN '1 siparis'
           WHEN 2 THEN '2-5 siparis'
           WHEN 3 THEN '6-10 siparis'
           ELSE '10dan fazla siparis' END AS sadakat_segmenti,
       COUNT(*) AS musteri_sayisi
FROM segmentli
GROUP BY segment_no
ORDER BY segment_no;

-- 1997 yılı çeyrek bazında gelir ve çeyrekler arası değişim
WITH ceyreklik AS (
    SELECT DATEPART(QUARTER, o.OrderDate) AS ceyrek_no,
           ROUND(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)), 2) AS gelir
    FROM Orders o
    INNER JOIN [Order Details] od ON od.OrderID = o.OrderID
    WHERE o.OrderDate >= '1997-01-01' AND o.OrderDate < '1998-01-01'
    GROUP BY DATEPART(QUARTER, o.OrderDate)
)
SELECT 'Q' + cast(ceyrek_no as varchar(1)) as ceyrek,
       gelir,
       LAG(gelir) OVER (ORDER BY ceyrek_no) AS onceki_ceyrek_gelir,
       ROUND(gelir - LAG(gelir) OVER (ORDER BY ceyrek_no), 2) AS tutar_degisimi,
       ROUND((gelir - LAG(gelir) OVER (ORDER BY ceyrek_no)) * 100.0
             / NULLIF(LAG(gelir) OVER (ORDER BY ceyrek_no), 0), 2) AS yuzde_degisim
FROM ceyreklik
ORDER BY ceyrek_no;

-- Yöneticilerin ekibinin toplam geliri
WITH calisan_gelir AS (
    SELECT o.EmployeeID,
           SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS gelir
    FROM Orders o
    INNER JOIN [Order Details] od ON od.OrderID = o.OrderID
    GROUP BY o.EmployeeID
)
SELECT m.EmployeeID,
       m.FirstName + ' ' + m.LastName AS yonetici,
       COUNT(e.EmployeeID) AS ekip_sayisi,
       ROUND(SUM(cg.gelir), 2) AS ekip_geliri
FROM Employees m
INNER JOIN Employees e       ON e.ReportsTo = m.EmployeeID
LEFT  JOIN calisan_gelir cg  ON cg.EmployeeID = e.EmployeeID
GROUP BY m.EmployeeID, m.FirstName, m.LastName
ORDER BY ekip_geliri DESC;

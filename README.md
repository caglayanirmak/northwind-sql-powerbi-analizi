# Northwind SQL ve Power BI Analizi

SQL Server (T-SQL) ile Northwind veritabanı üzerinde yapılmış uçtan uca bir analiz projesi. Veri keşfinden iş sorularına ve window fonksiyonlarıyla ileri analizlere kadar SQL ile analiz yapıldı. Sonuçlar Power BI ile etkileşimli bir dashboard'a dönüştürüldü ve iki araçla çapraz doğrulandı.

![Northwind Satış ve Gelir Analizi Dashboard](powerbi/dashboard.png)

## Amaç

Bir şirketin satış verisinden şu sorulara cevap bulmak:
- Gelir hangi ürünlerden, müşterilerden, ülkelerden ve kategorilerden geliyor?
- Gelir zaman içinde nasıl değişiyor?
- Çalışanlar ve kargo şirketleri nasıl performans gösteriyor?
- Müşteriler değerlerine ve sadakatlerine göre nasıl segmentlenir?

## Veri seti

Microsoft'un örnek veritabanı **Northwind** (1996-07-04 ile 1998-05-06 arası siparişler).
Gelir hesabı tüm sorgularda ve ölçülerde aynıdır: `UnitPrice * Quantity * (1 - Discount)`.

## Veri modeli

- Her sipariş (Orders) bir müşteriye aittir: Orders tablosundaki CustomerID, Customers tablosundaki CustomerID ile eşleşir. Siparişi alan çalışan EmployeeID ile Employees tablosuna, siparişi taşıyan kargo şirketi ise ShipVia ile Shippers tablosundaki ShipperID'ye bağlanır.
- `Orders.CustomerID` → `Customers.CustomerID` 
- `Orders.EmployeeID` → `Employees.EmployeeID` 
- `Orders.ShipVia` → `Shippers.ShipperID`

- Her siparişin bir OrderID' si vardır. Order Details tablosundaki OrderID, Orders tablosundaki OrderID ile eşleşir. Siparişlerdeki ürünlerinde benzersiz ProductID' leri vardır. Order Details tablosundaki ProductID ve Products tablosundaki ProductID eşleşir. Bu ürünlerinde kategorileri ve CategoryID' leri vardır: Bunlarda Products ve Categories tablolarında CategoryID' de eşleşir. Son olarak ürünlerin tedarikçilerinin benzersiz SupplierID' leri, Products ve Suppliers tablosunda SupplierID ile eşleşir.
- `[Order Details].OrderID` → `Orders.OrderID`
- `[Order Details].ProductID` → `Products.ProductID`
- `Products.CategoryID` → `Categories.CategoryID`
- `Products.SupplierID` → `Suppliers.SupplierID`

- Çalışanların hangi yöneticiye bağlı olduklarını Employees tablosundaki ReportsTo' daki ID ile EmployeeID' nin eşleşmesinden öğreniyoruz.
- `Employees.ReportsTo` → `Employees.EmployeeID` (çalışan-yönetici ilişkisi)

- Bir siparişin birden fazla kalemi olduğu için `Orders` ile `[Order Details]` birleştirilince satırlar çoğalır. Sipariş sayısı `COUNT(DISTINCT OrderID)` ile hesaplanır.

## SQL analizi

**Kullanılan teknikler:** `INNER / LEFT / self JOIN`, `GROUP BY / HAVING`, alt sorgu, `EXISTS`, CTE, window fonksiyonları (`RANK`, `NTILE`, `LAG`, kümülatif `SUM() OVER`), `CASE`, `NULLIF`, tarih fonksiyonları (`DATEDIFF`, `DATEPART`, `FORMAT`).

| Dosya | İçerik |
|---|---|
| `01_kesif.sql` | Tablolar, satır sayıları, tarih aralığı, eksik veri, toplam satış |
| `02_is_sorulari.sql` | 10 temel iş sorusu (ürün, müşteri, ülke, aylık gelir, çalışan, kategori, kargo) |
| `03_ileri_analiz.sql` | Window fonksiyonları, segmentasyon, çeyrek analizi, yönetici ekipleri |

## Power BI dashboard

Dosya: `powerbi/northwind.pbix` (Power BI Desktop, Windows). Veri SQL Server'daki `Northwind` veritabanından içe aktarıldı (Import modu).

**Veri hazırlama (Power Query):** Gereksiz sütunlar kaldırıldı, tarih sütunları `Tarih` tipine çevrildi, `Order Details` tablosuna `Gelir` sütunu eklendi.

**Veri modeli:** `Order Details` olgu tablosudur. `Orders`, `Products`, `Customers`, `Categories`, `Employees`, `Shippers` ve DAX ile oluşturulan `Tarih` tablosu "bire çok" (1:*), tek yönlü ilişkilerle bağlanmıştır. Tarih tablosu tarih tablosu olarak işaretlenmiş ve `Orders[OrderDate]`'e bağlıdır.

**DAX ölçüleri:**

| Ölçü | Açıklama |
|---|---|
| `Toplam Gelir` | `SUM('Order Details'[Gelir])`, `SUMX` ile de doğrulandı |
| `Toplam Adet` | Satılan toplam adet |
| `Sipariş Sayısı` | `DISTINCTCOUNT('Order Details'[OrderID])`, kategori ve ürün filtresiyle doğru çalışır |
| `Ortalama Sipariş Tutarı` | `DIVIDE([Toplam Gelir], [Sipariş Sayısı])` |
| `Müşteri Sayısı` | `DISTINCTCOUNT` ve `CROSSFILTER` ile, ürün ve kategori filtresine de duyarlı |
| `Ülke Payı (%)` | `CALCULATE` ve `ALL` ile ülkenin toplam gelirdeki payı |
| `Geç Kargolanan Sipariş` | `CALCULATE` ve `FILTER` ile `ShippedDate > RequiredDate` |

**Sayfadaki görseller:** 4 KPI kartı, aylık gelir çizgi grafiği, kategori halka grafiği, en çok gelir getiren 10 ürün, ülkelere göre gelir dağılımı (en yüksek gelir getiren ilk 10 ülke), yıl ve kategori dilimleyicileri.

**Modelleme notları:**
- Filtre "bir" taraftan "çok" tarafa akar. Kategori filtresi `Order Details`'e iner ama `Orders`'a çıkmaz. Bu yüzden sipariş sayısı `Orders` yerine `Order Details` üzerinden sayılır, müşteri sayısı için `CROSSFILTER` kullanılır.
- 1998-05 eksik bir aydır (veri 6 Mayıs'ta bitiyor), çizgi grafikten çıkarılmıştır.

**SQL ile çapraz doğrulama:** Toplam gelir, sipariş sayısı, müşteri sayısı ve Produce kategorisi için sipariş sayısı, müşteri sayısı ve gelir değerleri SQL Server sorgularıyla birebir aynı çıkmıştır.

## Nasıl çalıştırılır

**SQL:**
1. Microsoft'un `sql-server-samples` deposundaki Northwind kurulum betiğini (`instnwnd.sql`) SQL Server'da çalıştır.
2. Dosyaları sırayla SSMS'te çalıştır (`01` → `03`).
3. Kontrol: Toplam satış tutarı ile aylık, ülke ve kategori gelirlerinin toplamı aynı olmalıdır.

**Power BI:** `.pbix` dosyası Power BI Desktop ile açılır. Veri dosyanın içindedir, incelemek için SQL Server gerekmez. Yenilemek için Veriyi Dönüştür → Veri kaynağı ayarları'ndan kendi sunucu adını gir.

## Temel bulgular

**Dashboard'dan:**
- **Genel:** Toplam gelir 1.265.793,04. 830 sipariş, siparişi olan 89 müşteri, sipariş başına ortalama gelir 1.525,05.
- **Zaman:** Gelir 1996-07'den 1998-04'e dalgalanmalarla yükseliyor, en yüksek ay 1998-04. 1998-05 eksik ay olduğu için dışarıda bırakıldı.
- **Kategori:** Beverages (%21,16) ve Dairy Products (%18,53) birlikte gelirin %39,69'unu oluşturuyor.
- **Ürün:** Côte de Blaye (141.396,74) ilk sırada, ikinci sıradaki Thüringer Rostbratwurst'un (80.368,67) yaklaşık 1,8 katı. İlk 10 ürün toplam gelirin yaklaşık %44'ünü oluşturuyor.
- **Ülke:** USA (245.584,61) ve Germany (230.284,63) birlikte gelirin yaklaşık %37,6'sını oluşturuyor.

**SQL analizinden:**

- **En değerli müşteri:** QUICK-Stop (Germany), toplam gelir 110.277,30.
- **Çalışan:** En yüksek geliri Margaret Peacock (EmployeeID 4) getirdi, toplam gelir 232.890,85.
- **Kargo:** Tüm siparişlerin %4,46'sı geç kargolandı. En hızlı kargo şirketi Federal Shipping, siparişten kargolamaya ortalama 7,47 gün.
- **Müşteri segmentleri:** Gelire göre en değerli dilim (müşterilerin %25'i) toplam gelirin %67,36'sını getiriyor.

## Varsayımlar ve notlar

- Gelir, indirimler düşüldükten sonra hesaplanır, kargo ücreti (`Freight`) dahil değildir.
- Geç kargo yüzdesi iki paydayla verilir: tüm siparişler ve yalnızca kargolananlar.
- Müşteri başına ortalama sipariş iki tabanla verilir: tüm müşteriler ve siparişi olanlar.
- Müşteri sadakati analizinde hiç siparişi olmayan müşteriler `0 sipariş` grubunda gösterilir.
- Bu projenin veri modelleme, SQL sorguları, Power BI (DAX/görselleştirme) ve dokümantasyon aşamalarında; kod optimizasyonu, hata ayıklama ve süreç hızlandırma amacıyla yapay zeka araçlarından destek alınmıştır.


# Tài liệu Thiết kế — Vela (iOS Personal Finance App)

- **Ngày tạo:** 2026-12-23
- **Nền tảng:** iOS (nhắm trực tiếp iOS 26+ / iOS 27.3, 100% Swift & SwiftUI)
- **Môi trường phát triển:** Windows (không có Mac) + Build & đóng gói `.ipa` tự động qua GitHub Actions (`macos-latest`)

---

## 1. Ý định & Lý do (Intent & the Why)

Người dùng muốn xây dựng **Vela** — một ứng dụng quản lý chi tiêu và tài chính cá nhân trên iOS mang lại cảm giác dùng thật sự **sướng, "happy" và "wow"**.

Các ứng dụng quản lý chi tiêu hiện tại trên thị trường thường mắc phải 4 vấn đề lớn:
1. Giao diện cũ kỹ, thiếu cảm giác hiện đại của iOS thế hệ mới.
2. Icon màu mè, sặc sỡ, nhiều chi tiết thừa gây rối mắt.
3. Thao tác nhập liệu thủ công quá nhiều và nhàm chán.
4. Quá chung chung, thiếu tính năng đột phá, hoặc khóa những tiện ích đáng giá sau gói trả phí.

Vela được sinh ra để giải quyết trực diện 4 vấn đề đó: thẩm mỹ **Liquid Glass tối giản nhưng sang trọng**, nhập liệu gần như không ma sát theo đúng thói quen thanh toán thực tế tại Việt Nam (chuyển khoản là chính, Apple Pay khi có hỗ trợ), và đóng vai trò như một **trợ lý dòng tiền thông minh** kèm **quản lý hóa đơn định kỳ** hoàn toàn miễn phí.

---

## 2. Mục tiêu, Ngoài phạm vi & Điều tuyệt đối tránh

### Mục tiêu (Goals)
- **Thẩm mỹ iOS thế hệ mới:** Ứng dụng ngôn ngữ thiết kế **Liquid Glass** bản địa của SwiftUI (`.glassEffect`, `GlassEffectContainer`, chiều sâu kính mờ tự nhiên, chuyển động mượt 120Hz), tối giản nhưng tinh tế và sang trọng.
- **Nhập liệu gần như tự động:**
  - Chuyển khoản ngân hàng (chính): nhận ảnh chụp màn hình / biên lai chuyển khoản (qua iOS Shortcuts, chọn ảnh, hoặc dán từ Clipboard) → tự đọc số tiền, nội dung, thời gian, phân loại danh mục.
  - Apple Pay (phụ): tự động ghi nhận ngầm qua iOS Shortcuts Automation (`App Intents`), không cần mở app.
  - Tiền mặt / ghi nhanh: nhập 1 dòng ngôn ngữ tự nhiên (ví dụ `"cà phê sáng 45k"`, `"đổ xăng 80k"`) để tự bóc tách.
- **Trợ lý dòng tiền thông minh (Safe-to-Spend):** Mở app thấy ngay **hôm nay còn tiêu an toàn được bao nhiêu** sau khi đã trừ chi tiêu, hóa đơn sắp đóng và khoản trích mục tiêu tiết kiệm; có dự báo tốc độ tiêu cuối tháng và cảnh báo sớm.
- **Quản lý hóa đơn rõ ràng:** Theo dõi hóa đơn nào **Đã đóng**, **Sắp đến hạn**, **Đang chờ**, hay **Quá hạn**; nhắc lịch trước ngày đóng; tự động giữ chỗ tiền hóa đơn ra khỏi Safe-to-Spend; và gợi ý khớp bill chuyển khoản để đánh dấu Đã đóng.
- **Build mượt không cần Mac:** Quản lý dự án bằng `XcodeGen`, biên dịch, chạy unit test và xuất file `Vela.ipa` hoàn toàn tự động qua GitHub Actions.

### Ngoài phạm vi ở bản v1 (Non-Goals)
- Không kết nối trực tiếp API ngân hàng hoặc tự đọc SMS/thông báo ngân hàng (iOS không cho phép ứng dụng bên thứ 3 thực hiện).
- Không quản lý danh mục đầu tư phức tạp (chứng khoán, crypto, bất động sản) hay sổ nợ/chia tiền nhóm nhiều người ở v1.
- Không yêu cầu backend server riêng hay tài khoản đăng nhập (dữ liệu nằm 100% trên thiết bị).
- Không tạo Home Screen Widget hay Share Extension riêng ở v1 để giữ trọn **1 App ID duy nhất** (thuận tiện sideload bằng Apple ID miễn phí).

### Điều tuyệt đối tránh (Anti-Goals)
- Giao diện rối mắt, bảng biểu chằng chịt kiểu Excel thu nhỏ.
- Hệ icon nhiều màu lòe loẹt, emoji lạm dụng, hoặc hiệu ứng gradient "sến".
- Bắt người dùng phải trải qua 5–6 bước chọn tay mỗi lần ghi một khoản chi nhỏ.
- Để mất dữ liệu khi người dùng cài lại file `.ipa` (bắt buộc phải có tính năng sao lưu/khôi phục JSON cực dễ dùng).

---

## 3. Ràng buộc thực tế (Constraints)

1. **Không có máy Mac:** Toàn bộ code được viết trên Windows (`d:\workspaces\Vela`). Không được phụ thuộc vào thao tác chỉnh tay trong Xcode UI; cấu trúc project phải được định nghĩa bằng văn bản (`project.yml` với `XcodeGen`).
2. **Thiết bị đích:** iPhone chạy **iOS 27.3**. Có thể khai thác trực tiếp các API hiện đại của iOS 26+/27 (SwiftUI Liquid Glass, SwiftData, Swift Charts, App Intents, Vision OCR, và Apple Intelligence `FoundationModels` có kiểm tra khả dụng runtime).
3. **Phát hành cá nhân qua `.ipa` (Sideloading):** Do người dùng không nhắc tới tài khoản Apple Developer trả phí, thiết kế mặc định nhắm tới **1 App ID duy nhất** (không tách target Extension phụ) để tương thích hoàn hảo với giới hạn 3 App ID của Apple ID miễn phí (Sideloadly / SideStore / AltStore), đồng thời tránh phụ thuộc iCloud/CloudKit hay Push Notifications (APNs). Thay vào đó dùng **Local Notifications** và **JSON Backup/Restore**.
4. **Giới hạn bảo mật iOS:** Không đọc trực tiếp SMS hay thông báo ngân hàng → giải quyết bằng Apple Pay Shortcuts Automation + chụp/chia sẻ biên lai chuyển khoản qua Shortcut `App Intent`.

---

## 4. Các phương án đã cân nhắc (Approaches)

Trước khi chốt thiết kế, 3 phương án kiến trúc đã được đặt lên bàn cân:

1. **Phương án 1 — Thuần Native SwiftUI · 1 Target · 100% Offline:**
   - SwiftUI + SwiftData + XcodeGen + 1 App ID + Apple Vision OCR + bộ quy tắc (regex) tự viết cho các ngân hàng VN.
   - *Đánh đổi:* 100% offline và riêng tư tuyệt đối, nhưng dễ đọc nhầm khi các ngân hàng VN thay đổi bố cục biên lai hoặc khi người dùng nhập câu tự nhiên phức tạp.
2. **Phương án 2 — Thuần Native SwiftUI · 1 Target · Thông minh linh hoạt (ĐƯỢC CHỌN):**
   - Giữ trọn nền tảng 100% Swift/SwiftUI, Liquid Glass gốc, SwiftData và **1 App ID** như Phương án 1, nhưng thiết kế bộ phân tích giao dịch theo **kiến trúc 2 tầng**:
     - Mặc định on-device: Apple Vision OCR + Apple Intelligence `FoundationModels` (nếu iPhone hỗ trợ) + bộ phân tích tiếng Việt offline làm dự phòng.
     - Tùy chọn nâng cao: người dùng có thể dán **API key miễn phí** (như Gemini) trong Settings để đọc chuẩn gần như mọi mẫu biên lai ngân hàng/ví điện tử VN và phân tích câu tự nhiên phức tạp.
   - *Lý do chọn:* Giải quyết triệt để bài toán chuyển khoản đa ngân hàng VN (nguồn giao dịch chính của người dùng), mang lại cảm giác "đột phá, wow", mà vẫn giữ nguyên sự gọn nhẹ của 1 App ID khi build bằng GitHub Actions.
3. **Phương án 3 — Đa Target đầy đủ (Main App + Share Extension + WidgetKit):**
   - Tích hợp sâu hơn vào Share Sheet và màn hình chính.
   - *Đánh đổi:* Tốn 3 App ID và yêu cầu cấu hình App Groups phức tạp, dễ đụng trần khi sideload miễn phí (nhất là nếu dùng kèm SideStore/AltStore). Có thể mở rộng sang phương án này ở giai đoạn sau nếu cần.

---

## 5. Thiết kế Sản phẩm & Trải nghiệm (Product & UX Design)

### 5.1 Ngôn ngữ thiết kế: Minimalist Luxury Liquid Glass
- **Chất liệu:** Dùng vật liệu Liquid Glass gốc của SwiftUI cho thanh điều hướng, thẻ tóm tắt nổi, nút nhập nhanh và thanh lọc. Các thẻ nội dung bên dưới dùng nền bề mặt sạch, khoảng thở rộng (generous whitespace), tránh lồng quá nhiều lớp kính gây đục.
- **Màu sắc `[Đề xuất]`:**
  - Nền trung tính sạch (hỗ trợ mượt cả Light Mode & Dark Mode theo hệ thống; ưu tiên cảm giác sang trọng kiểu obsidian/slate ở Dark Mode và alabaster ở Light Mode).
  - **1 màu nhấn duy nhất (Accent)** tiết chế cho hành động chính và trạng thái tích cực; màu hổ phách (amber) cho hóa đơn "Sắp đến hạn" / cảnh báo tốc độ tiêu; màu đỏ dịu (muted coral/red) cho "Quá hạn" / vượt ngân sách.
- **Biểu tượng:** 100% **SF Symbols đơn sắc** (monochrome / hierarchical) với nét mảnh tinh tế — tuyệt đối không dùng icon nhiều màu hay emoji làm biểu tượng danh mục.
- **Kiểu chữ:** Font hệ thống SF Pro / SF Pro Rounded cho con số tiền tệ lớn, bật `.monospacedDigit()` để mọi cột số tiền thẳng hàng và không giật khi cập nhật. Đơn vị tiền tệ mặc định là **VND (`₫`)** với định dạng phân cách hàng nghìn chuẩn Việt Nam (`45.000 ₫`, rút gọn `45k` / `1,2tr` ở chỗ nhập nhanh hoặc nhãn biểu đồ).

### 5.2 Cấu trúc điều hướng `[Đề xuất]`
Thanh tab nổi Liquid Glass gồm **4 tab chính** + **1 nút nhập nhanh (Quick Add)** luôn dễ với bằng ngón cái:

1. **Tổng quan (Home):** Trạng thái dòng tiền hôm nay & hành động nhanh.
2. **Giao dịch (Activity):** Danh sách thu/chi theo ngày, tìm kiếm & lọc nhanh.
3. **Hóa đơn (Bills):** Quản lý toàn bộ hóa đơn & gói định kỳ theo trạng thái.
4. **Phân tích (Insights):** Biểu đồ chi tiêu, dự báo dòng tiền & quỹ mục tiêu tiết kiệm.

*(Cài đặt / Settings đặt ở nút biểu tượng góc trên cùng của màn hình Tổng quan để giữ thanh tab chỉ 4 mục gọn gàng.)*

### 5.3 Phác thảo các màn hình chính

#### Màn hình 1: Tổng quan (Home)
```text
┌──────────────────────────────────────┐
│ Vela  ·  Tháng 12            [⚙︎]    │
│                                      │
│  ┌────────────────────────────────┐  │
│  │  AN TOÀN CHI HÔM NAY           │  │
│  │  420.000 ₫                     │  │
│  │  Còn 3.780.000 ₫ cho 9 ngày    │  │
│  │  [━━━━━━━━━━░░░░░] Nhịp tốt    │  │
│  └────────────────────────────────┘  │
│                                      │
│  Sắp đến hạn (2)           Xem tất cả│
│  ┌────────────────────────────────┐  │
│  │ ⚡ Tiền điện · 2 ngày · 650k   │  │
│  │ ☁︎ iCloud+   · 4 ngày ·  59k   │  │
│  └────────────────────────────────┘  │
│                                      │
│  Gần đây                             │
│  • Highlands Coffee       -55.000 ₫  │
│  • GrabCar                -82.000 ₫  │
│  • Lương tháng 12     +22.000.000 ₫  │
│                                      │
│ [Tổng quan][Giao dịch][Hóa đơn][PT][+]│
└──────────────────────────────────────┘
```

#### Màn hình 2: Hóa đơn (Bills)
```text
┌──────────────────────────────────────┐
│ Hóa đơn                      [+ Mới] │
│ [Tất cả] [Sắp đóng] [Đã đóng]        │
│                                      │
│  ┌────────────────────────────────┐  │
│  │ Tháng 12 · Còn phải đóng       │  │
│  │ 4.209.000 ₫   (Đã đóng 3/5)    │  │
│  └────────────────────────────────┘  │
│                                      │
│  SẮP ĐẾN HẠN                         │
│  ┌────────────────────────────────┐  │
│  │ ⚡ Tiền điện         650.000 ₫ │  │
│  │    Hạn 25/12 (còn 2 ngày) [Đóng]│  │
│  ├────────────────────────────────┤  │
│  │ ☁︎ iCloud+             59.000 ₫ │  │
│  │    Hạn 27/12 (còn 4 ngày) [Đóng]│  │
│  └────────────────────────────────┘  │
│                                      │
│  ĐÃ ĐÓNG THÁNG NÀY                   │
│  • Tiền nhà             3.500.000 ₫ ✓│
│  • Viettel 4G             120.000 ₫ ✓│
│  • Netflix                260.000 ₫ ✓│
└──────────────────────────────────────┘
```

#### Sheet Nhập nhanh & Đọc Bill (Quick Capture)
```text
┌──────────────────────────────────────┐
│  [ Quét / Dán Bill ]   [ Apple Pay ] │
│                                      │
│  ┌────────────────────────────────┐  │
│  │ "cà phê sáng 45k"              │  │
│  └────────────────────────────────┘  │
│                                      │
│  Xem trước tự động phân tích:        │
│  • Số tiền:   45.000 ₫               │
│  • Nội dung:  Cà phê sáng            │
│  • Danh mục:  Ăn uống                │
│  • Khớp HĐ?:  Không                  │
│                                      │
│           [ Lưu giao dịch ]          │
└──────────────────────────────────────┘
```

### 5.4 Luồng nghiệp vụ cốt lõi

#### A. Nhập liệu không ma sát (3 đường vào)
1. **Đọc ảnh bill chuyển khoản (Chính):**
   - Người dùng có thể: (a) chạy Shortcut *"Gửi bill vào Vela"* ngay từ Share Sheet / chạm lưng máy (Back Tap) sau khi chuyển khoản, (b) bấm nút *Dán ảnh từ Clipboard* trong Quick Capture, hoặc (c) chọn ảnh từ Thư viện ảnh.
   - Ảnh đi qua **Apple Vision OCR** (`VNRecognizeTextRequest` hỗ trợ tiếng Việt + tiếng Anh) ngay trên máy để trích xuất toàn bộ văn bản.
   - Văn bản OCR đi qua **Parser 2 tầng** để trả về: `amount`, `merchant/note`, `date`, `type (chi/thu)`, `suggestedCategory`, và `paymentMethod (.bankTransfer)`.
   - Nếu giao dịch khớp với một hóa đơn chưa đóng trong tháng (cùng tầm số tiền hoặc từ khóa tên hóa đơn), Vela hiện gợi ý 1 chạm: *"Khớp hóa đơn Tiền điện — Đánh dấu đã đóng?"*.
   - Người dùng xem lại thẻ kết quả gọn nhẹ và xác nhận (hoặc bật chế độ tự lưu nếu chạy ngầm qua Shortcut).
2. **Apple Pay tự động (Phụ):**
   - Cung cấp App Intent `LogApplePayTransactionIntent` nhận `amount`, `merchant`, `cardName` từ iOS Shortcuts Automation (*When I tap a wallet pass / Apple Pay transaction*).
   - Tự động gán danh mục dựa trên tên cửa hàng / lịch sử đã học và gửi 1 thông báo cục bộ ngắn xác nhận đã ghi (`"Vela đã ghi: -65.000 ₫ tại Highlands Coffee"`).
   - Có màn hình hướng dẫn từng bước thiết lập Shortcut ngay trong Settings của Vela.
3. **Nhập 1 dòng tự nhiên:**
   - Gõ hoặc đọc giọng nói (iOS dictation) các câu kiểu `"bún bò 50k"`, `"siêu thị 320.000"`, `"nhận thưởng 2tr"`.
   - Bộ parser phân tích real-time khi người dùng gõ và hiển thị thẻ xem trước ngay phía dưới để bấm Lưu trong 1 giây.

#### B. Quản lý Hóa đơn & Định kỳ (Bills & Recurring)
- Mỗi hóa đơn (`Bill`) gồm: tên, danh mục, số tiền dự kiến (hỗ trợ cả số tiền cố định như Netflix và số tiền biến động như tiền điện/nước — cho phép sửa số tiền thực tế lúc bấm Đóng), ngày đến hạn trong kỳ, chu kỳ (`monthly`, `quarterly`, `yearly`, `oneTime`, `installment` với số kỳ `current/total`), số ngày nhắc trước (mặc định 3 ngày), và trạng thái theo kỳ hiện tại:
  - **Quá hạn (`overdue`):** Đã qua ngày đến hạn của kỳ hiện tại nhưng chưa đóng.
  - **Sắp đến hạn (`dueSoon`):** Còn trong vòng 7 ngày tới hạn (có thể tùy chỉnh).
  - **Đang chờ (`upcoming`):** Còn xa hơn 7 ngày trong kỳ hiện tại.
  - **Đã đóng (`paid`):** Đã thanh toán kỳ hiện tại (liên kết trực tiếp với 1 `Transaction` tương ứng).
- Khi bấm **Đóng hóa đơn**:
  - Tự động tạo 1 `Transaction` tương ứng (trừ khi đã liên kết với bill chuyển khoản vừa quét) và chuyển trạng thái kỳ này sang **Đã đóng**.
  - **Xử lý hóa đơn quá hạn qua kỳ mới `[Đề xuất]`:** Mỗi `Bill` định kỳ quản lý 1 ngày đến hạn đang hoạt động (`nextDueDate`) kèm lịch sử `BillPayment`. Nếu hóa đơn chưa đóng khi sang kỳ mới, nó giữ trạng thái **Quá hạn** cho tới khi người dùng đánh dấu Đã đóng (lúc đó `nextDueDate` mới tịnh tiến sang kỳ kế tiếp; với trả góp đủ số kỳ thì tự đánh dấu hoàn tất). Cách này giữ giao diện tối giản và tránh trùng lặp khi khớp bill tự động.
- Tự động lên lịch **Local Notification** nhắc trước ngày đóng và đúng ngày đóng.

#### C. Trợ lý dòng tiền thông minh (Safe-to-Spend & Forecast)
- **Kỳ ngân sách thống nhất `[Đề xuất]`:** Mặc định theo tháng (từ ngày 1 đến cuối tháng), cho phép người dùng đổi **ngày bắt đầu kỳ lương** (ví dụ ngày 25 hàng tháng) trong Settings. Cả 3 màn hình **Tổng quan**, **Hóa đơn** và **Phân tích** đều dùng chung 1 cửa sổ kỳ ngân sách (`BudgetPeriod`) để số liệu khớp nhau 1:1. Với hóa đơn theo quý (`quarterly`) hoặc năm (`yearly`), hệ thống giữ chỗ toàn bộ số tiền vào đúng kỳ có ngày đến hạn.
- **Công thức Safe-to-Spend `[Đề xuất]`:**
  - `Tổng nguồn chi kỳ này` = Ngân sách kỳ người dùng đặt (hoặc tổng thu nhập đã ghi trong kỳ nếu chọn chế độ theo thu nhập).
  - `Khoản đã giữ chỗ` = Tổng số tiền các **Hóa đơn chưa đóng** trong kỳ (bao gồm cả hóa đơn quá hạn còn nợ) + Tổng phần **trích mục tiêu tiết kiệm chưa nạp** trong kỳ (`max(0, mức trích dự kiến - đã nạp trong kỳ)`).
  - `Số dư khả dụng đầu ngày hôm nay` = `Tổng nguồn chi kỳ này - Tổng đã chi trước hôm nay - Tổng tiền đã nạp vào mục tiêu trong kỳ - Khoản đã giữ chỗ`.
  - `Hạn mức gốc hôm nay` = `Số dư khả dụng đầu ngày hôm nay / Số ngày còn lại trong kỳ (tính cả hôm nay)`.
  - `Safe-to-Spend hôm nay` = `Hạn mức gốc hôm nay - Chi tiêu biến động hôm nay` (không trừ các khoản thanh toán hóa đơn vì hóa đơn đã được giữ chỗ riêng).
  - *Lợi ích:* Nếu hạn mức hôm nay là 100.000 ₫ và bạn tiêu 60.000 ₫, màn hình giảm ngay về 40.000 ₫ để phản hồi trực quan; nếu tiêu lố hôm nay (ví dụ 120.000 ₫), hiện rõ trạng thái vượt nhịp hôm nay và tự cân bằng lại hạn mức từ ngày mai. Nếu tổng số dư cả kỳ bị âm, hiển thị rõ mức vượt ngân sách kỳ.
- **Dự báo cuối tháng (Burn-rate Forecast):**
  - Tính tốc độ chi trung bình/ngày của các khoản chi biến động trong kỳ, ngoại suy đến cuối kỳ để báo 1 trong 3 trạng thái: *Nhịp tốt*, *Hơi nhanh*, hoặc *Nguy cơ hụt tiền* (kèm số tiền dự kiến dư/thiếu cuối kỳ).
- **Quỹ mục tiêu (Savings Goals) `[Đề xuất]`:**
  - Tạo mục tiêu tiết kiệm (tên, số tiền đích, hạn đích, số tiền muốn trích mỗi kỳ).
  - Mỗi lần nạp tiền vào mục tiêu tạo một bản ghi riêng (`SavingsContribution`), **không** tính là chi tiêu (`Transaction`) để tránh làm méo biểu đồ chi tiêu và dự báo burn-rate, nhưng vẫn tự động trừ vào phần giữ chỗ mục tiêu trong `Safe-to-Spend` để không bao giờ bị trừ hai lần.
- **Phân tích & Biểu đồ (Swift Charts):**
  - Xu hướng chi tiêu theo ngày/tuần/tháng, cơ cấu theo danh mục (chạm vào để xem chi tiết), so sánh kỳ này với kỳ trước.

#### D. Danh mục mặc định `[Đề xuất]`
Bộ danh mục tinh gọn, dùng SF Symbols đơn sắc (người dùng có thể thêm/sửa/ẩn):
- **Chi tiêu:** Ăn uống (`fork.knife`), Di chuyển (`car.fill`), Mua sắm (`bag`), Hóa đơn & Nhà cửa (`house`), Giải trí (`sparkles`), Sức khỏe (`heart`), Giáo dục (`book`), Khác (`circle.grid.2x2`).
- **Thu nhập:** Lương (`banknote`), Thưởng (`gift`), Hoàn tiền / Khác (`arrow.down.left.circle`).

---

## 6. Kiến trúc Kỹ thuật & Pipeline GitHub Actions

### 6.1 Stack công nghệ
- **Ngôn ngữ & UI:** Swift 6, SwiftUI (Liquid Glass APIs), Swift Charts.
- **Lưu trữ:** SwiftData (mô hình cục bộ: `Transaction`, `Category`, `Bill`, `BillPayment`, `SavingsGoal`, `SavingsContribution`, `BudgetSettings`).
- **Tự động hóa hệ thống:** `AppIntents` (nhận Apple Pay & ảnh bill từ Shortcuts, chạy chung trong Main App Target → chỉ tốn **1 App ID**).
- **OCR & AI 2 tầng:**
  - `Vision` (`VNRecognizeTextRequest`) trích xuất văn bản từ ảnh bill trên máy.
  - Protocol `TransactionParsingService` điều phối thứ tự ưu tiên:
    1. **Gemini API Parser** (nếu người dùng đã bật và lưu API key trong **Keychain** + có mạng).
    2. **Apple FoundationModels Parser** (on-device LLM của iOS 26+/27 nếu thiết bị hỗ trợ Apple Intelligence).
    3. **Vietnamese Heuristic/Regex Parser** (luôn hoạt động offline 100%, nhận diện số tiền `45k`, `1.2tr`, `150,000 VND`, `500.000 đ`, nội dung chuyển khoản các ngân hàng phổ biến VN như Vietcombank, Techcombank, MBBank, VPBank, BIDV, ACB, TPBank, MoMo).
- **Bảo mật & Sao lưu:**
  - API key lưu trong **iOS Keychain** (không lưu trong `UserDefaults` hay file backup JSON).
  - Khóa app tùy chọn bằng `LocalAuthentication` (Face ID / Passcode).
  - Xuất / Nhập toàn bộ dữ liệu dạng file `.json` (qua Share Sheet / Files app) và xuất báo cáo `.csv`.

### 6.2 Cấu trúc thư mục dự án `[Đề xuất]`
```text
Vela/
├── project.yml                         # Cấu hình XcodeGen (không cần sửa .xcodeproj tay)
├── .github/
│   └── workflows/
│       └── build-ios.yml               # CI: generate -> unit test -> build & export Vela.ipa
├── Vela/
│   ├── App/                            # VelaApp, ContentView, Theme/LiquidGlass DesignSystem
│   ├── Models/                         # SwiftData models (Transaction, Bill, Category, SavingsGoal...)
│   ├── Services/
│   │   ├── CashflowEngine.swift        # Tính Safe-to-Spend, dự báo burn-rate, trạng thái hóa đơn
│   │   ├── OCRService.swift            # Apple Vision OCR
│   │   ├── Parsers/                    # Hybrid parser (Gemini / FoundationModels / VN Regex)
│   │   ├── BillMatcher.swift           # Khớp giao dịch với hóa đơn sắp đến hạn
│   │   ├── NotificationService.swift   # Local Notifications nhắc lịch hóa đơn
│   │   ├── BackupService.swift         # Export/Import JSON & CSV
│   │   └── KeychainService.swift       # Lưu API key an toàn
│   ├── Intents/                        # App Intents cho Apple Pay & Shortcuts quét bill
│   └── Features/
│       ├── Home/                       # Tổng quan & Safe-to-Spend
│       ├── Transactions/               # Danh sách giao dịch & Quick Capture
│       ├── Bills/                      # Quản lý hóa đơn & định kỳ
│       ├── Insights/                   # Biểu đồ Swift Charts & Quỹ mục tiêu
│       └── Settings/                   # Ngân sách, ngày lương, AI key, Backup, Hướng dẫn Shortcut
└── VelaTests/                          # Unit tests (CashflowEngine, Parsers, BillMatcher, Backup)
```

### 6.3 Pipeline GitHub Actions (`build-ios.yml`)
- **Trigger:** Chạy tự động khi push lên nhánh `main`, khi mở Pull Request, hoặc bấm tay (`workflow_dispatch`).
- **Các bước trên runner `macos-latest`:**
  1. Checkout source code.
  2. Cài đặt `xcodegen` (qua Homebrew) và chạy `xcodegen generate` để sinh `Vela.xcodeproj`.
  3. Chạy `xcodebuild test` trên iOS Simulator cho toàn bộ `VelaTests` (đảm bảo công thức Safe-to-Spend, chuyển trạng thái hóa đơn, parser tiếng Việt và backup JSON luôn đúng trước khi đóng gói).
  4. Chạy `xcodebuild build` ở cấu hình `Release` cho `generic/platform=iOS` với `CODE_SIGNING_ALLOWED=NO`.
  5. Đóng gói `Payload/Vela.app` thành `Vela.ipa` và upload lên **GitHub Actions Artifacts** (để người dùng tải về máy Windows và cài thẳng lên iPhone qua Sideloadly / SideStore).

---

## 7. Phần dành cho người triển khai (What's Left to the Builder)

Người lập kế hoạch và triển khai có toàn quyền quyết định các chi tiết kỹ thuật bên trong mà không cần hỏi lại người dùng, miễn là tuân thủ thiết kế trên:
- Chi tiết thông số padding, corner radius, blur intensity và animation spring cụ thể của các component Liquid Glass trong `DesignSystem`.
- Cấu trúc prompt cụ thể cho `FoundationModels` và `GeminiAPIParser`, cũng như bộ test case cho các mẫu biên lai ngân hàng VN.
- Thiết kế schema JSON cụ thể cho `BackupService` (có gắn `schemaVersion` để nâng cấp an toàn về sau).
- Lựa chọn chính xác phiên bản Xcode / iOS Simulator có sẵn trên `macos-latest` runner của GitHub Actions tại thời điểm build.
- Thứ tự chia nhỏ các task triển khai (MVP cốt lõi chạy được và build ra `.ipa` sớm trước, sau đó bồi đắp lần lượt các tính năng nâng cao).

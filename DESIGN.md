# Vela Design System (iOS 26/27 Liquid Glass)

Single source of truth for **Vela**, a native SwiftUI personal finance and bill-tracking iOS app built for Vietnam (VND currency, bank transfer receipts, Apple Pay Shortcuts). Target viewport: `390x884` logical points (iPhone standard portrait).

---

## 1. Platform & Material Architecture

Vela applies **Apple Liquid Glass** (`liquid-glass` system material) selectively on **navigation and floating chrome**, while primary data lives on a **separate opaque Layer 1 surface**.

| Layer | Role | Material Rule |
| :--- | :--- | :--- |
| Layer 0 (Base Canvas) | Full-screen background | Solid neutral obsidian (Dark) or warm alabaster (Light). No gradients, no purple glow, no mesh blobs. |
| Layer 1 (Content Cards) | Hero Safe-to-Spend card, bill rows, transaction groups, charts, goal cards | Solid opaque surface with a 1px hairline border. High contrast, zero blur stacking. |
| Layer 2 (Floating Chrome) | Floating bottom tab bar, detached `+` Quick Capture button, segmented filter pills, top circular icon buttons, Quick Capture sheet shell | Translucent Liquid Glass (`backdrop-filter: blur(28px) saturate(160%)` in HTML; `.glassEffect()` / `GlassEffectContainer` in SwiftUI) with a subtle specular top edge highlight and crisp outer border. |

**Accessibility fallbacks:**
- `accessibilityReduceTransparency`: switch Layer 2 floating chrome to opaque surface (`#1C1E24` Dark / `#FFFFFF` Light) with 1px hairline border.
- `accessibilityReduceMotion`: disable spring/morph transitions and render immediate state changes.
- Dynamic Type: all rows expand vertically without clipping or overlapping amounts.

---

## 2. Color System

Derived from UI/UX Pro Max (`minimalism`, `liquid-glass`, monochrome dark + burnished gold accent) and verified for **WCAG >= 4.5:1** body text contrast in both modes. Zero violet, purple, or lavender anywhere in the system.

### Dark Mode (Flagship Default)

| Token | Value | Usage | Contrast Check |
| :--- | :--- | :--- | :--- |
| `--bg-canvas` | `#090A0C` | Full-screen base background | Base |
| `--bg-card` | `#131518` | Primary content cards | Layer 1 surface |
| `--bg-surface-secondary` | `#1B1E23` | Icon wells, input fills, inset progress tracks | Base inset |
| `--border-hairline` | `rgba(255, 255, 255, 0.08)` | 1px card border and row dividers | Non-text UI |
| `--glass-fill` | `rgba(28, 30, 36, 0.68)` | Floating tab bar, pills, top utility buttons | Chrome layer |
| `--glass-highlight` | `rgba(255, 255, 255, 0.16)` | Specular top border on Liquid Glass elements | Chrome highlight |
| `--text-primary` | `#F5F5F4` | Headlines, hero numbers, row titles, amounts | 16.8:1 on `#131518` |
| `--text-secondary` | `#A1A1AA` | Subtitles, metadata, dates, inactive tab labels | 7.2:1 on `#131518` |
| `--text-tertiary` | `#71717A` | Decorative separators and disabled states only | Non-body |
| `--accent` | `#D4A853` | Primary CTA highlight, active ring, primary chart series, goal progress | 9.1:1 with `#090A0C` |
| `--on-accent` | `#090A0C` | Text/icons on `--accent` fill | 9.1:1 |
| `--status-positive` | `#34D399` | Income amounts, paid checkmarks, "Nhịp tốt" pace | 9.9:1 on `#131518` |
| `--status-caution` | `#F59E0B` | Upcoming due-soon bills, "Hơi nhanh" pace | 8.7:1 on `#131518` |
| `--status-overdue` | `#F87171` | Overdue bills, over-budget warning | 6.5:1 on `#131518` |

### Light Mode (Verified Secondary)

| Token | Value | Usage | Contrast Check |
| :--- | :--- | :--- | :--- |
| `--bg-canvas` | `#F7F7F5` | Warm alabaster full-screen background | Base |
| `--bg-card` | `#FFFFFF` | Primary content cards | Layer 1 surface |
| `--bg-surface-secondary` | `#EFEFED` | Icon wells, input fills, inset progress tracks | Base inset |
| `--border-hairline` | `rgba(12, 10, 9, 0.08)` | 1px card border and row dividers | Non-text UI |
| `--glass-fill` | `rgba(255, 255, 255, 0.74)` | Floating tab bar, pills, top utility buttons | Chrome layer |
| `--glass-highlight` | `rgba(255, 255, 255, 0.92)` | Inner specular edge on Liquid Glass | Chrome highlight |
| `--text-primary` | `#0C0A09` | Headlines, hero numbers, row titles, amounts | 19.8:1 on `#FFFFFF` |
| `--text-secondary` | `#57534E` | Subtitles, metadata, dates, inactive tab labels | 7.6:1 on `#FFFFFF` |
| `--text-tertiary` | `#78716C` | Decorative separators and disabled states only | Non-body |
| `--accent` | `#A16207` | Burnished gold accent, active indicator, primary chart series | 5.2:1 with `#FFFFFF` |
| `--on-accent` | `#FFFFFF` | Text/icons on `--accent` fill | 5.2:1 |
| `--status-positive` | `#047857` | Income text, paid label, "Nhịp tốt" pace text | 5.5:1 on `#FFFFFF` |
| `--status-caution` | `#B45309` | Due-soon text, "Hơi nhanh" pace text (`#D97706` for icons/bars) | 5.0:1 on `#FFFFFF` |
| `--status-overdue` | `#DC2626` | Overdue bills text, over-budget warning | 4.8:1 on `#FFFFFF` |

---

## 3. Typography (Native iOS SF Pro)

- **Native iOS SwiftUI:** Apple **SF Pro** system fonts (`.system(.largeTitle, design: .default)` for headers and lists, `.system(..., design: .rounded)` optional for hero figures) paired with `.monospacedDigit()` on every numeric value.
- **Stitch HTML Previews:** `-apple-system, BlinkMacSystemFont, "SF Pro Display", "SF Pro Text", "Be Vietnam Pro", sans-serif` (load `Be Vietnam Pro` weights `400;500;600` to keep crisp Vietnamese diacritics and balanced iOS proportions across Linux/Windows renderers; omit `Inter`).
- **Optical Weights:** Restrict weights to `400` (Regular), `500` (Medium), and `600` (Semibold). Avoid chunky `700` bold on Vietnamese labels.
- **Currency Unit Refinement (`₫`):** Always render the `₫` symbol smaller and lighter beside large figures (`font-size: 0.62em`, `font-weight: 500`, `opacity: 0.62`, small `2px` left margin) for restrained Apple Wallet typography.
- **Numeric Formatting:** `font-variant-numeric: tabular-nums` on **all** monetary amounts, percentages, and bill countdowns. Use compact notation (`3,78tr`, `285k`) for secondary subtitles, summary ratios, and chart labels.

| Style | Size / Line-Height | Weight | Tracking | Usage |
| :--- | :--- | :--- | :--- | :--- |
| Hero Number | `42px / 46px` | `600` (Semibold) | `-0.03em` | Safe-to-Spend figure (`420.000` + small `₫`) |
| Screen Title | `28px / 34px` | `600` (Semibold) | `-0.02em` | Top headers (`Hóa đơn`, `Giao dịch`, `Phân tích`) |
| Card Total | `26px / 32px` | `600` (Semibold) | `-0.02em` | Bills remaining total, Insights projected balance |
| Section Label | `13px / 18px` | `500` (Medium) | `-0.01em` | Short sentence-case headers (`Sắp đóng`, `Gần đây`, `Mục tiêu`) |
| Row Title | `15px / 20px` | `500` (Medium) | `-0.01em` | Merchant names, bill titles, goal names |
| Row Amount | `15px / 20px` | `600` (Semibold) | `-0.01em` | Right-aligned tabular VND amounts |
| Row Subtitle | `13px / 18px` | `400` (Regular) | `0` | Single concise fact (`Apple Pay`, `Còn 2 ngày`, `05/12`) |
| Pill / Button | `13px / 16px` | `500` (Medium) | `0` | Filter pills and compact actions |
| Tab Label | `10px / 12px` | `500` (Medium) | `0` | Floating bottom tab bar labels |

---

## 4. Low-Text & Whitespace Discipline (Ít chữ, nhiều khoảng thở)

Inspired by Apple Wallet and iOS 26 system apps, every screen removes redundant labels so numbers and icons breathe:

1. **One icon, one meaning:** Never write `"Ăn uống"` beside a fork-and-knife icon or `"Di chuyển"` beside a car icon on transaction rows. Show only the single secondary fact (`Apple Pay`, `Chuyển khoản`, `✓ Hóa đơn`).
2. **Zero empty-state noise:** Omit negative confirmation lines like `"Khớp hóa đơn: Không"`. Only display a bill-match chip when a real match exists.
3. **Short sentence-case labels:** Replace long uppercase headers (`AN TOÀN CHI HÔM NAY`, `CÒN PHẢI ĐÓNG KỲ NÀY`, `TỰ ĐỘNG PHÂN TÍCH`) with crisp short labels (`Hôm nay`, `Còn lại`, `Dự kiến dư`).
4. **Minimal row chrome:** Use subtle chevrons (`›`) on overview rows and clean circular check-rings (`○`) or monochrome `+` icon buttons inside action rows (avoid heavy repeated text buttons like `Đóng` or `Nạp thêm`).
5. **Generous breathing room:**
   - Hero card padding: `24px`.
   - Section-to-section spacing: `24px`.
   - Row vertical padding: `14px`–`16px`.
   - Compact preview inside Quick Capture: one visual summary card with 2 chips, zero 5-row form tables.

---

## 5. Layout, Spacing & Elevation

- **Viewport:** `390x884` mobile iPhone portrait.
- **Safe Areas:** Top `54px` (Dynamic Island + status bar clearance); Bottom `34px` home indicator clearance.
- **Equal Horizontal Margins:** `20px` left and right (`350px` active content width on `390px`).
- **8pt Rhythm Scale:** `4px`, `8px`, `12px`, `16px`, `20px`, `24px`, `32px`.
- **Corner Radius Scale:**
  - Hero Card: `24px`
  - Standard Grouped Card: `18px`
  - Inset Input / Preview Block: `16px`
  - Icon Container: `10px` (rounded square `36x36px`)
  - Liquid Glass Pills, Filter Bar, Tab Bar, `+` Button: `9999px` (capsule / full circle)
- **Containment Rule:** Maximum **2 nested containers** deep (Canvas → Card → Inset item).
- **Scroll Clearance:** Every tab screen reserves `112px` bottom padding below the last list item so nothing collides with the floating Liquid Glass tab bar.
- **Touch Targets:** Minimum `44x44px` interactive hit target on every button, icon button, tab item, and row action, with at least `8px` spacing between adjacent controls.

---

## 6. Iconography & Component Rules

- **Zero Emojis:** No emoji characters anywhere in navigation, categories, bills, status badges, or empty states.
- **Monochrome Vector Icons (SF Symbols style):** Consistent `1.5px` stroke weight, `18px`–`20px` icon size inside neutral `36x36px` rounded-square wells (`#1B1E23` Dark / `#EFEFED` Light). No rainbow category icon circles.
- **Floating Bottom Navigation (Exact Shared Shell):**
  - Anchored `24px` above bottom edge (`bottom: 24px`), `20px` horizontal margins.
  - **Left capsule (`flex: 1`, height `62px`, Liquid Glass):** 4 evenly spaced tabs (`Tổng quan`, `Giao dịch`, `Hóa đơn`, `Phân tích`). Active tab uses a subtle pill fill (`rgba(255,255,255,0.10)` Dark / `rgba(12,10,9,0.06)` Light) and `--text-primary` icon + label with a tiny gold dot; inactive tabs use `--text-secondary`.
  - **Right detached circle (`62x62px`, Liquid Glass, `12px` gap from capsule):** Plus (`+`) icon button for Quick Capture.
- **Primary Button:** Capsule height `52px`, burnished gold fill (`#D4A853` Dark / `#A16207` Light) or high-contrast solid fill for the single sheet action (`Lưu`).

---

## 7. Screen Blueprints & Copy Sheet (`390x884`)

1. **`Tổng quan (Home, Dark)`**
   - Top bar: Wordmark `Vela` + subtle compact pill `Th.12` on left; circular Liquid Glass settings gear button (`44x44px`) on right.
   - Safe-to-Spend hero card (`24px` padding, `24px` radius): top row `Hôm nay` (left) + `Nhịp tốt` pill (right); large tabular `420.000` + refined small `₫`; 1-line subtitle `Còn 3,78tr · 9 ngày`; slim `6px` gold progress track (`68%`).
   - Section header `Sắp đóng` + `Tất cả` link: 2 airy rows (`Tiền điện EVN` / `Còn 2 ngày` amber / `650.000 ₫` / `›`, and `iCloud+` / `Còn 4 ngày` / `59.000 ₫` / `›`).
   - Section header `Gần đây`: 3 airy rows (`Highlands Coffee` / `Apple Pay` / `-55.000 ₫`, `GrabCar` / `Chuyển khoản` / `-82.000 ₫`, `Lương tháng 12` / `Chuyển khoản` / `+22.000.000 ₫`).
   - Floating Liquid Glass tab bar (`Tổng quan` active) + detached `+` button.

2. **`Hóa đơn (Bills, Dark)`**
   - Top bar: Title `Hóa đơn` (`28px` semibold) on left; circular Liquid Glass `+` button (`44x44px`) on right.
   - Liquid Glass segmented filter: `Sắp đóng` (active) | `Đã đóng` | `Tất cả`.
   - Spacious summary card: top row `Còn lại` + `3/6 đã đóng` pill; large `4.209.000` + small `₫`; slim `50%` gold progress bar.
   - Section `Sắp đóng` (3 airy rows with minimal `24x24px` circular check-ring button on the right, expanded tap area):
     - `Tiền điện EVN` · `2 ngày` (amber) · `650.000 ₫`
     - `iCloud+` · `4 ngày` · `59.000 ₫`
     - `Trả góp MacBook` · `Kỳ 4/12` · `3.500.000 ₫`
   - Section `Đã đóng` (2 clean rows visible with generous air above floating tab bar):
     - `Tiền nhà` · `05/12` · `3.500.000 ₫` + emerald check
     - `Netflix` · `14/12` · `260.000 ₫` + emerald check
   - Floating Liquid Glass tab bar (`Hóa đơn` active) + detached `+` button.

3. **`Nhập nhanh & Đọc bill (Quick Capture, Dark)`**
   - Dimmed backdrop showing subtle softened silhouette of Home.
   - Frosted Liquid Glass bottom sheet (`32px` top radius, centered `36x4px` grabber, header `Ghi nhanh` + close `X`).
   - Two compact top chips: `Quét bill` | `Apple Pay`.
   - Airy Spotlight-style input box (`#1B1E23`, subtle gold border ring): `cà phê sáng 45k` + muted mic icon.
   - Single compact parsed preview card (no 5-row form table): centered or left-aligned large `45.000` + small `₫`, title `Cà phê sáng`, and one horizontal row of 2 monochrome tappable chips: `[fork-knife icon] Ăn uống` and `Chuyển khoản`. Zero `"Số tiền:"`, `"Nội dung:"`, `"Danh mục:"`, `"Khớp hóa đơn: Không"` labels.
   - Single full-width primary capsule button `Lưu`.

4. **`Giao dịch (Activity, Dark)`**
   - Top bar: Title `Giao dịch` + circular Liquid Glass search button.
   - Filter pills: `Tất cả` (active), `Chuyển khoản`, `Apple Pay`.
   - Airy single-row summary card: `Chi 8,42tr` | `Thu +22tr`.
   - Date groups with single-fact subtitles only:
     - `Hôm nay`: `Highlands Coffee` (`Apple Pay`, `-55.000 ₫`), `GrabCar` (`Chuyển khoản`, `-82.000 ₫`).
     - `Hôm qua`: `Bún bò Huế` (`Chuyển khoản`, `-65.000 ₫`), `WinMart` (`Apple Pay`, `-248.000 ₫`).
     - `21/12`: `Lương tháng 12` (`Chuyển khoản`, `+22.000.000 ₫`), `Tiền nhà` (`✓ Hóa đơn`, `-3.500.000 ₫`).
   - Floating Liquid Glass tab bar (`Giao dịch` active) + detached `+` button.

5. **`Phân tích & Mục tiêu (Insights, Dark)`**
   - Top bar: Title `Phân tích` + compact pill `Th.12`.
   - Forecast card: top row `Dự kiến dư` + `Nhịp tốt` pill; large `+2.150.000` + small `₫`; 1-line compact note `285k/ngày`; clean dual SVG curve (solid gold actual vs dashed gray safe baseline) with 3 sparse ticks (`25/11`, `10/12`, `24/12`) and tiny inline dot legend (`Thực tế · An toàn`).
   - Category card (`Chi tiêu`): 4 slim horizontal bars (`Nhà & HĐ · 42% · 3,54tr`, `Ăn uống · 28% · 2,36tr`, `Di chuyển · 15% · 1,26tr`, `Khác · 15% · 1,26tr`).
   - Goals card (`Mục tiêu`): 2 spacious rows (`Du lịch Nhật · 53%` / `18,5tr / 35tr`, `Quỹ dự phòng · 70%` / `42tr / 60tr`) with minimal circular `+` icon buttons (`36x36px` visual, `44x44px` tap target).
   - Floating Liquid Glass tab bar (`Phân tích` active) + detached `+` button.

6. **`Tổng quan (Home, Light Mode)`**
   - Exact layout, font, copy, spacing, iconography, and low-text parity with Screen 1 (`Tổng quan, Dark`), rendered in the verified Light Mode palette (`#F7F7F5` canvas, `#FFFFFF` cards, `#A16207` burnished gold accent, `rgba(255,255,255,0.74)` Liquid Glass chrome).

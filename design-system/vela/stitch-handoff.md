# Vela Stitch Handoff (Ready for SwiftUI Build)

- **Stitch Project Title:** `Vela — iOS Personal Finance (Liquid Glass)`
- **Stitch Project ID:** `1725127278358497134`
- **Stitch URL:** https://stitch.google.com/projects/1725127278358497134
- **Last Verified:** 2026-12-23
- **DESIGN.md Sync ETag (before local `3/6` spec note):** `"6107499e06ed5cdbf13f3cfb8733a602adc5b654b9c4082831fba86003b12a58"`

---

## Canvas Nodes

| Role | Title | Canvas Node ID | Source URI | Frame | SwiftUI Target |
| :--- | :--- | :--- | :--- | :---: | :--- |
| Design System | Vela Design System | `node_6220452269340208919` | `DESIGN.md` | `960x540` | `Vela/App/Theme/` (`DesignTokens.swift`, `LiquidGlassChrome.swift`) |
| Screen 1 | Tổng quan (Home - Dark) | `node_7909627391532677041` | `screens/home-dark/TongQuan.html` | `390x884` | `Vela/Features/Home/HomeView.swift` |
| Screen 2 | Hóa đơn (Bills - Dark) | `node_9320938538374135230` | `screens/bills-dark/HoaDon.html` | `390x884` | `Vela/Features/Bills/BillsView.swift` |
| Screen 3 | Nhập nhanh & Đọc bill (Quick Capture - Dark) | `node_7385094999900764346` | `screens/quick-capture-dark/NhapNhanh.html` | `390x884` | `Vela/Features/Transactions/QuickCaptureSheet.swift` |
| Screen 4 | Giao dịch (Activity - Dark) | `node_6737695953340461124` | `screens/activity-dark/GiaoDich.html` | `390x884` | `Vela/Features/Transactions/ActivityView.swift` |
| Screen 5 | Phân tích & Mục tiêu (Insights - Dark) | `node_14422198215535263089` | `screens/insights-dark/PhanTich.html` | `390x884` | `Vela/Features/Insights/InsightsView.swift` |
| Screen 6 | Tổng quan (Home - Light Mode) | `node_10446720764029372402` | `screens/home-light/TongQuanLight.html` | `390x884` | Light Mode verification for `HomeView.swift` & `DesignTokens.swift` |

---

## Linked Local Artifacts
- Product Design Spec: [2026-12-23-vela-ios-finance-design.md](../../docs/superpowers/specs/2026-12-23-vela-ios-finance-design.md)
- Stitch / SwiftUI Design System: [DESIGN.md](../../DESIGN.md)
- UI/UX Pro Max Master System: [MASTER.md](./MASTER.md)
- UI/UX Pro Max W3C Tokens: [tokens.json](./tokens.json)
- Taste Skill & Visual Verification Report: [taste-audit.md](./taste-audit.md)

---

## Key Implementation Notes for SwiftUI Phase
1. Use native **iOS 26/27 Liquid Glass** (`.glassEffect()` / `GlassEffectContainer`) exclusively on the floating bottom tab bar capsule, detached circular `+` button, segmented filter pills, top circular icon buttons, and Quick Capture sheet shell.
2. Keep Layer 1 cards opaque (`#131518` Dark / `#FFFFFF` Light) with `1px` hairline border (`rgba(255,255,255,0.08)` Dark / `rgba(12,10,9,0.08)` Light).
3. Use `SF Symbols` (monochrome, hierarchical weight matching `1.5px` stroke) in `36x36pt` neutral rounded-square wells (`cornerRadius: 10`). Zero emojis.
4. Apply `.monospacedDigit()` on every VND currency `Text`, countdown, and percentage.
5. Respect `@Environment(\.accessibilityReduceTransparency)` and `@Environment(\.accessibilityReduceMotion)`.

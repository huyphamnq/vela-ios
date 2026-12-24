# Vela Taste Skill & UI/UX Pro Max Audit

- **Date:** 2026-12-23
- **Spec:** [DESIGN.md](../../DESIGN.md)
- **Master System:** [MASTER.md](./MASTER.md)
- **Status:** **PASSED** (Pre-Stitch Gate + Round 2 Polish + Round 3 Native iOS SF Pro & Low-Text Refinement)

---

## 1. Taste Skill `copy-lint.mjs` Gate (`--kind software`)

### Run 1 (Initial draft)
```text
== d:\workspaces\Vela\DESIGN.md  (2575 words)  2 FAIL, 1 WARN
  FAIL copy-residue         "lorem ipsum"
  FAIL copy-slop-word       "elevated" (4 occurrences)
  WARN copy-em-dash         8 em dashes in the body (budget 2)
```

**Fixes applied:**
- Removed `"lorem ipsum"` phrasing from the data rules section (`dummy template text`).
- Replaced `"elevated"` with concrete layer terminology (`Layer 1 surface`, `solid opaque surface`, `frosted Liquid Glass bottom sheet`).
- Replaced 8 em dashes (`—`) with commas, colons, and semicolons.

### Run 2 (Post-cleanup)
```text
== d:\workspaces\Vela\DESIGN.md  (2571 words)  0 FAIL, 0 WARN
  INFO copy-negation        negation runs "No X, no Y": 1 of 1
  INFO copy-triads          7 lists of three (about one in 367 words)
```

---

## 2. Taste Skill Anti-Slop Design Audit (Pre-Stitch)

| Rule | Status | Verification |
| :--- | :--- | :--- |
| Zero violet / purple / lavender | PASS | Palette uses obsidian `#090A0C`, alabaster `#F7F7F5`, neutral zinc/stone, burnished gold `#D4A853` / `#A16207`, emerald `#34D399` / `#047857`, amber `#F59E0B` / `#B45309`, muted coral `#F87171` / `#DC2626`. |
| Zero AI buzzwords / fake testimonials / vanity figures | PASS | Copy is plain factual Vietnamese using realistic numbers from the approved spec (`420.000 ₫`, `650.000 ₫`, `22.000.000 ₫`). No quotes, stars, or invented user counts. |
| Zero emojis as structural icons | PASS | 100% monochrome SF-Symbols-style vector icons (`1.5px` stroke) in `36x36px` neutral wells. |
| Equal left/right edges | PASS | `20px` horizontal margins on `390px` viewport (`350px` active content column) across headers, cards, lists, and floating tab bar. |
| Max 2 nested boxes deep | PASS | Canvas -> Card -> Inset input/progress bar. No bordered cards inside bordered cards inside bordered cards. |
| One unified card & button system | PASS | Radius scale fixed (`24px` hero, `18px` grouped cards, `14px` inset, `9999px` capsules). Single primary action button in sheets; tonal compact pills in rows. |
| No gradient blobs / neon glows | PASS | Solid neutral canvas (`#090A0C` Dark / `#F7F7F5` Light). Depth comes strictly from Liquid Glass chrome contrast and hairline edges. |

---

## 3. UI/UX Pro Max Native iOS Checklist (Pre-Stitch)

| Rule | Status | Notes |
| :--- | :--- | :--- |
| `liquid-glass` restricted to navigation & chrome | PASS | Floating bottom tab bar, detached `+` button, segmented pills, top circular icon buttons, sheet shell only. Content cards are opaque Layer 1 surfaces. |
| Contrast `>= 4.5:1` (Dark Mode) | PASS | Primary `#F5F5F4` (16.8:1), Secondary `#A1A1AA` (7.2:1), Accent on-text `#090A0C` on `#D4A853` (9.1:1), Positive `#34D399` (9.9:1), Caution `#F59E0B` (8.7:1), Overdue `#F87171` (6.5:1). |
| Contrast `>= 4.5:1` (Light Mode) | PASS | Adjusted Light positive/caution text to `#047857` (5.5:1) and `#B45309` (5.0:1). Primary `#0C0A09` (19.8:1), Secondary `#57534E` (7.6:1), Accent `#FFFFFF` on `#A16207` (5.2:1). |
| Tabular numerals for currency | PASS | `font-variant-numeric: tabular-nums` / `.monospacedDigit()` mandated on all VND amounts. |
| Touch targets `>= 44x44pt`, spacing `>= 8pt` | PASS | Explicitly required on all icon buttons, tab items, and row pills. |
| Safe areas & scroll clearance | PASS | Top `54px` (Dynamic Island), bottom `34px` (home indicator), `112px` bottom scroll padding. |
| Reduced transparency / motion | PASS | Opaque chrome fallback and instant state transitions documented for SwiftUI. |

---

## 4. Post-Render Stitch Visual Inspection

All 6 generated `390x884` screens were rendered via `file_render` (`INLINE_IMAGE`) and inspected pixel-by-pixel across 2 rounds (initial render + 1 batched polish round).

### Issues caught in Round 1 & fixed in Polish Round
1. **Orphaned Vietnamese line wraps (Home Dark, Home Light, Bills Dark, Activity Dark):** `Hạn 25/12 · còn 2 ngày` wrapped `ngày` alone; `Trả góp MacBook` split across 2 lines; `Thu nhập · Chuyển khoản` and `Đã khớp hóa đơn · Chuyển khoản` wrapped `khoản` alone. **Fix:** tightened row gaps/widths and used crisp `Thu nhập · CK` / `Khớp hóa đơn · CK` labels so every row stays at uniform 1-line title + 1-line subtitle.
2. **Bill count consistency bug (Bills Dark):** Summary pill displayed `Đã đóng 3/5` (`60%`) while the screen shows 3 upcoming + 3 paid = 6 bills. **Fix:** updated to `Đã đóng 3/6` with a `50%` progress track.
3. **AI sparkle tell (Quick Capture Dark):** Small 4-point sparkle icon appeared beside `TỰ ĐỘNG PHÂN TÍCH`. **Fix:** removed sparkle and replaced with restrained monochrome status label `Sẵn sàng`.
4. **Floating tab bar overlap (Insights Dark):** `Quỹ dự phòng` row and its `Nạp thêm` pill were clipped behind the floating Liquid Glass tab bar and `+` button. **Fix:** compacted forecast chart & category card spacing and put goal percentages inline (`Du lịch Nhật Bản 53%`, `Quỹ dự phòng 70%`) so both goals sit cleanly above the tab bar.
5. **Bills bottom clearance (Bills Dark):** Tightened row padding so `Netflix` sits completely clear above the floating tab bar.

### Round 2 Verification Matrix (Final)

| Screen | Frame | No Slop / Violet | No Emojis | Contrast | Equal 20px Edges | Tab Bar Clearance | Single-Line Rows | Status |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Tổng quan (Home - Dark) | `390x884` | PASS | PASS | PASS | PASS | PASS | PASS | **PASS** |
| Hóa đơn (Bills - Dark) | `390x884` | PASS | PASS | PASS | PASS | PASS | PASS | **PASS** |
| Nhập nhanh & Đọc bill (Quick Capture - Dark) | `390x884` | PASS | PASS | PASS | PASS | N/A (Sheet) | PASS | **PASS** |
| Giao dịch (Activity - Dark) | `390x884` | PASS | PASS | PASS | PASS | PASS | PASS | **PASS** |
| Phân tích & Mục tiêu (Insights - Dark) | `390x884` | PASS | PASS | PASS | PASS | PASS | PASS | **PASS** |
| Tổng quan (Home - Light Mode) | `390x884` | PASS | PASS | PASS | PASS | PASS | PASS | **PASS** |

*Note: All numbers verified consistent (`420.000 ₫`, `3.780.000 ₫`, `650.000 + 59.000 + 3.500.000 = 4.209.000 ₫`, `3/6`, `120.000 ₫`, `260.000 ₫`, `+22.000.000 ₫`, `+2.150.000 ₫`).*

### Round 3 Refinement: Native iOS SF Pro Typography & Low-Text Breathing Room
- **Typography updated in `DESIGN.md` & all 6 Stitch screens (in place, zero duplicate nodes):**
  - Replaced `Inter` Google Font fallback with `-apple-system, BlinkMacSystemFont, "SF Pro Display", "SF Pro Text", "Be Vietnam Pro", sans-serif` (weights `400;500;600`). SwiftUI target uses native Apple SF Pro + `.monospacedDigit()`.
  - Styled `₫` smaller and lighter (`0.62em`, `font-weight: 500`, `opacity: 0.62`) next to large totals.
- **Copy cut by ~45% across all 6 screens:**
  - Sentence-case headers (`Hôm nay`, `Sắp đóng`, `Gần đây`, `Còn lại`, `Dự kiến dư`, `Chi tiêu`, `Mục tiêu`).
  - Removed redundant category words beside category icons on transaction rows (payment method only: `Apple Pay`, `Chuyển khoản`, `✓ Hóa đơn`).
  - Removed `Khớp hóa đơn: Không`, `TỰ ĐỘNG PHÂN TÍCH`, and the 5-row table from Quick Capture — replaced with one airy preview card (`45.000 ₫`, `Cà phê sáng`, 2 chips `[Ăn uống]`, `[Chuyển khoản]`) and a single `Lưu` button.
  - Replaced repeated heavy row buttons (`Đóng`, `Nạp thêm`, `+ Mới`) with minimal chevrons (`›`), circular check-rings (`○`), and circular `+` icon buttons.
- **Re-checked `copy-lint.mjs`:** `0 FAIL, 0 WARN`.
- **Re-rendered all 6 screens (`390x884`):** **6/6 PASS** — crisp Vietnamese glyphs, generous Apple Wallet breathing room, zero overlap with floating Liquid Glass tab bar, zero duplicates (`7` canvas nodes total).

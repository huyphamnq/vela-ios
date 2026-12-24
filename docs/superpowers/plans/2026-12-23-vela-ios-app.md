# Vela iOS Personal Finance App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build **Vela**, a native iOS 26/27 SwiftUI Liquid Glass personal finance and bill-tracking app packaged into an unsigned `Vela.ipa` via `XcodeGen` and GitHub Actions (`macos-latest`), with Safe-to-Spend math, bill rollover, hybrid Vietnamese OCR/AI receipt parsing, Apple Pay App Intents, and JSON backup/restore.

**Architecture:** Single-target SwiftUI + SwiftData iOS app (`Vela`) plus deterministic XCTest target (`VelaTests`), declared completely in `project.yml` (XcodeGen) so Windows edits compile, unit-test, and export `.ipa` on GitHub Actions `macos-latest`. Pure domain services (`BudgetPeriod`, `CashflowEngine`, `VietnameseRegexParser`, `BillMatcher`, `BackupService`, `VNDFormatter`) stay decoupled from SwiftUI views so core math, parsing, and backup invariants are fully unit-tested before UI wiring.

**Tech Stack:** Swift 6, SwiftUI (iOS 26/27 `.glassEffect()` / `GlassEffectContainer`), SwiftData, Swift Charts, AppIntents, Vision (`VNRecognizeTextRequest`), optional `FoundationModels` (Apple Intelligence, availability-gated) and Gemini REST API (Keychain-backed), `UNUserNotificationCenter`, `LocalAuthentication`, `XcodeGen`, GitHub Actions (`macos-latest`).

**Spec:** [2026-12-23-vela-ios-finance-design.md](../specs/2026-12-23-vela-ios-finance-design.md), [DESIGN.md](../../../DESIGN.md), and [stitch-handoff.md](../../../design-system/vela/stitch-handoff.md).

## Global Constraints

- **Platform & App ID:** iOS `26.0` deployment target (runs on user's iOS `27.3` device), Swift `6.0`, **1 App ID** (`com.vela.finance`), zero Extension targets (preserves free Apple ID sideload limit).
- **No local Mac:** Project structure lives strictly in `project.yml` (XcodeGen); never rely on manual Xcode UI edits. CI workflow `.github/workflows/build-ios.yml` runs `xcodegen generate`, `xcodebuild test`, `xcodebuild build CODE_SIGNING_ALLOWED=NO` (Release, `generic/platform=iOS`), packages `Payload/Vela.app` into `Vela.ipa`, and uploads it as a workflow artifact.
- **Colors (verbatim from `DESIGN.md`, zero violet/purple/lavender):**
  - Dark Mode: Canvas `#090A0C`, Card `#131518`, Secondary `#1B1E23`, Hairline `white @ 8%`, Glass fill `#1C1E24 @ 68%`, Glass highlight `white @ 16%`, Primary text `#F5F5F4`, Secondary text `#A1A1AA`, Tertiary `#71717A`, Accent `#D4A853` (`#090A0C` on-accent), Positive `#34D399`, Caution `#F59E0B`, Overdue `#F87171`.
  - Light Mode: Canvas `#F7F7F5`, Card `#FFFFFF`, Secondary `#EFEFED`, Hairline `#0C0A09 @ 8%`, Glass fill `white @ 74%`, Glass highlight `white @ 92%`, Primary text `#0C0A09`, Secondary text `#57534E`, Tertiary `#78716C`, Accent `#A16207` (`#FFFFFF` on-accent), Positive text `#047857`, Caution text `#B45309` (`#D97706` bars/icons), Overdue `#DC2626`.
- **Typography & Liquid Glass:** Native SF Pro (`.system(...)`) with `.monospacedDigit()` on every VND figure, percentage, and countdown. Large totals render `₫` at `0.62em`, medium weight, `0.62` opacity. Apply Liquid Glass **only** on navigation/floating chrome (floating bottom tab bar + detached `+` circle, segmented pills, top circular icon buttons, Quick Capture sheet shell); keep Layer 1 content cards solid opaque. Respect `@Environment(\.accessibilityReduceTransparency)` (opaque fallback) and `@Environment(\.accessibilityReduceMotion)`.
- **Icon, Layout & Low-Text Discipline:** 100% monochrome SF Symbols in `36x36pt` neutral rounded-square wells (`cornerRadius: 10`), zero emojis, `20pt` equal horizontal screen margins, min `44x44pt` touch targets with `>= 8pt` spacing, `112pt` bottom scroll clearance, max 2 nested bordered boxes, sentence-case headers (`Hôm nay`, `Sắp đóng`, `Gần đây`, `Còn lại`, `Dự kiến dư`, `Chi tiêu`, `Mục tiêu`), no repeating category names beside category icons, no `"Khớp hóa đơn: Không"` noise.
- **Data, Privacy & Security:** Local-only SwiftData (no backend/auth). API keys live in iOS Keychain only (never `UserDefaults` or backup JSON). JSON backup/restore is required to survive sideload `.ipa` reinstalls. Optional Face ID lock via `LocalAuthentication`.
- **Windows Test Execution Note:** This workspace runs on Windows without `xcodebuild`. Local steps verify file integrity, YAML/JSON syntax, and Swift structural consistency; `xcodebuild test` and `.ipa` build verification execute on GitHub Actions `macos-latest` when pushed to GitHub.

## Review Focus

1. **Payday clamping on short months** (e.g., `periodStartDay = 31` in February 2026 and leap-year February 2028) must never produce invalid dates or skip a cycle -> pinned in Task 2 (`BudgetPeriodTests`).
2. **Over-today-pace vs. over-period-budget & final-day (`remainingDays = 1`) Safe-to-Spend math** must report today's overshoot distinctly from period insolvency, exclude bill-linked transactions from today's variable spend, and never divide by zero -> pinned in Task 3 (`CashflowEngineTests`).
3. **Excess savings goal deposits (`deposited > plannedPerPeriod`)** must clamp `reservedGoals` to `0` rather than going negative or inflating Safe-to-Spend -> pinned in Task 3 (`CashflowEngineTests`).
4. **Vietnamese bank receipt OCR noise** (11-digit account numbers, reference IDs, timestamps, `"Phí: 0 VND"` near `"- 650,000 VND"`) must extract the real transaction amount, not an account number, date, or zero fee -> pinned in Task 4 (`TransactionParserTests`).
5. **JSON backup restore integrity & corrupt-file safety** must preserve entity relationships across a fresh SwiftData store without duplicating default categories, leave live data untouched if JSON is corrupt or has an unsupported `schemaVersion`, and never include Keychain API keys -> pinned in Task 5 (`BackupServiceTests`).

## File Structure

```text
Vela/
├── .gitignore
├── project.yml                                     # XcodeGen project definition (1 App ID)
├── .github/workflows/build-ios.yml                 # CI: xcodegen -> test -> Release build -> Vela.ipa
├── Vela/
│   ├── App/
│   │   ├── VelaApp.swift                           # Entry point, ModelContainer, seeding, Face ID gate
│   │   ├── ContentView.swift                       # 4-tab shell + floating Liquid Glass bar + Quick Capture sheet
│   │   └── Theme/
│   │       ├── DesignTokens.swift                  # Dark/Light colors, radii, spacing, contrast-verified roles
│   │       ├── VNDFormatter.swift                  # Full/compact VND formatting, AmountText, input parsing
│   │       └── LiquidGlassChrome.swift             # LiquidGlass chrome modifiers, tab bar, icon well, card
│   ├── Models/
│   │   ├── VelaModels.swift                        # SwiftData @Model types & domain enums
│   │   └── DefaultCategories.swift                 # Monochrome SF Symbols seed categories
│   ├── Services/
│   │   ├── BudgetPeriod.swift                      # Payday-aligned date windowing
│   │   ├── CashflowEngine.swift                    # Safe-to-Spend, burn-rate forecast, bill status & rollover
│   │   ├── KeychainService.swift                   # Secure Gemini API key storage
│   │   ├── OCRService.swift                        # Vision VNRecognizeTextRequest (vi-VN, en-US)
│   │   ├── BillMatcher.swift                       # Matches parsed transfer against unpaid bills
│   │   ├── NotificationService.swift               # Local notifications for upcoming/due bills
│   │   ├── BackupService.swift                     # Versioned JSON backup/restore & CSV export
│   │   └── Parsers/
│   │       ├── TransactionParsingService.swift     # Protocol, ParsedTransaction, HybridTransactionParser
│   │       ├── VietnameseRegexParser.swift         # Offline VN NL + multi-bank receipt heuristic parser
│   │       ├── FoundationModelParser.swift         # Optional on-device Apple Intelligence parser
│   │       └── GeminiAPIParser.swift               # Optional user-key Gemini REST parser
│   ├── Intents/
│   │   └── VelaAppIntents.swift                    # Apple Pay & bank receipt Shortcuts intents
│   ├── Features/
│   │   ├── Home/HomeView.swift                     # Stitch Screen 1 & 6 parity
│   │   ├── Bills/
│   │   │   ├── BillsView.swift                     # Stitch Screen 2 parity
│   │   │   ├── BillFormSheet.swift                 # Create/edit bill or installment
│   │   │   └── PayBillSheet.swift                  # Confirm payment & variable actual-amount override
│   │   ├── Transactions/
│   │   │   ├── ActivityView.swift                  # Stitch Screen 4 parity
│   │   │   ├── QuickCaptureSheet.swift             # Stitch Screen 3 parity
│   │   │   ├── QuickCaptureViewModel.swift         # Live parse, OCR scan, bill-match suggestion
│   │   │   └── TransactionDetailSheet.swift        # View/edit/delete transaction
│   │   ├── Insights/
│   │   │   ├── InsightsView.swift                  # Stitch Screen 5 parity (Swift Charts + goals)
│   │   │   ├── GoalFormSheet.swift                 # Create/edit savings goal
│   │   │   └── GoalDepositSheet.swift              # Record SavingsContribution
│   │   └── Settings/
│   │       ├── SettingsView.swift                  # Budget mode, payday, AI key, backup, Face ID
│   │       └── ShortcutsGuideView.swift            # Step-by-step Apple Pay & Back Tap receipt guide
│   └── Resources/
│       ├── Info.plist
│       └── Assets.xcassets/
│           ├── Contents.json
│           └── AppIcon.appiconset/Contents.json
└── VelaTests/
    ├── VelaSmokeTests.swift
    ├── BudgetPeriodTests.swift
    ├── CashflowEngineTests.swift
    ├── TransactionParserTests.swift
    ├── BillMatcherTests.swift
    ├── BackupServiceTests.swift
    └── VNDFormatterTests.swift
```

---

### Task 1: Project Scaffolding, XcodeGen (`project.yml`), Git Init & GitHub Actions `.ipa` Pipeline

**Files:**
- Create: `.gitignore`
- Create: `project.yml`
- Create: `Vela/Resources/Info.plist`
- Create: `Vela/Resources/Assets.xcassets/Contents.json`
- Create: `Vela/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json`
- Create: `Vela/App/VelaApp.swift` (minimal compiling shell; finalized in Task 6)
- Create: `VelaTests/VelaSmokeTests.swift`
- Create: `.github/workflows/build-ios.yml`

**Interfaces:**
- Consumes: none.
- Produces: XcodeGen targets `Vela` (`com.vela.finance`, iOS `26.0`, Swift `6.0`, zero extensions) and `VelaTests`; CI workflow emitting `Vela.ipa` artifact.

- [ ] **Step 1: Initialize git repository and add `.gitignore`**
  Exclude `*.xcodeproj`, `build/`, `DerivedData/`, `Payload/`, `*.ipa`, `.DS_Store`, `*.xcuserdata`, while keeping `docs/`, `design-system/`, `DESIGN.md`, `project.yml`, `Vela/`, `VelaTests/`, and `.github/`.

- [ ] **Step 2: Author `project.yml` for XcodeGen**
  Configure `name: Vela`, `deploymentTarget: { iOS: "26.0" }`, `SWIFT_VERSION: "6.0"`, `SWIFT_STRICT_CONCURRENCY: complete`, `CODE_SIGNING_ALLOWED: "NO"` default for simulator/unsigned CI builds. Define `Vela` (`type: application`, `PRODUCT_BUNDLE_IDENTIFIER: com.vela.finance`, sources `Vela`, `Info.plist`, `Assets.xcassets`) and `VelaTests` (`type: bundle.unit-test`, sources `VelaTests`, dependency `target: Vela`).

- [ ] **Step 3: Create `Vela/Resources/Info.plist` and minimal `Assets.xcassets` JSON manifests**
  Include `CFBundleDisplayName` (`Vela`), `CFBundleShortVersionString` (`1.0.0`), `CFBundleVersion` (`1`), `NSFaceIDUsageDescription` (Vietnamese: `"Dùng Face ID để bảo vệ dữ liệu tài chính trong Vela."`), `NSPhotoLibraryUsageDescription` (Vietnamese: `"Chọn ảnh biên lai chuyển khoản để tự động đọc giao dịch."`), portrait orientation lock for iPhone, and `ITSAppUsesNonExemptEncryption = false`.

- [ ] **Step 4: Create minimal `Vela/App/VelaApp.swift` and `VelaTests/VelaSmokeTests.swift`**
  `VelaSmokeTests.testAppBundleIdentifier()` verifies `Bundle.main` / test target compiles cleanly.

- [ ] **Step 5: Create `.github/workflows/build-ios.yml`**
  Triggers: `push` (`main`), `pull_request`, `workflow_dispatch`. Runner: `macos-latest`. Steps:
  1. `actions/checkout@v4`
  2. Install `xcodegen` via `brew install xcodegen` (if missing) and run `xcodegen generate`.
  3. Discover an available iPhone simulator UDID dynamically (`xcrun simctl list devices available -j` via Python), then run:
     `xcodebuild test -project Vela.xcodeproj -scheme Vela -destination "id=$SIM_ID" -resultBundlePath build/TestResults.xcresult CODE_SIGNING_ALLOWED=NO`
  4. Build Release device app:
     `xcodebuild build -project Vela.xcodeproj -scheme Vela -configuration Release -sdk iphoneos -destination "generic/platform=iOS" -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO`
  5. Package `build/DerivedData/Build/Products/Release-iphoneos/Vela.app` into `Payload/Vela.app` and `zip -r -y Vela.ipa Payload`.
  6. Upload `Vela.ipa` via `actions/upload-artifact@v4` (retention 30 days).

- [ ] **Step 6: Verify JSON/YAML structure locally and commit**
  Run PowerShell check parsing `Info.plist` (XML), `Contents.json` files (`ConvertFrom-Json`), and ensuring `.github/workflows/build-ios.yml` contains all 5 steps.
  Commit: `chore: scaffold XcodeGen project and GitHub Actions ipa pipeline`

---

### Task 2: SwiftData Models, Monochrome Default Categories & `BudgetPeriod` Windowing

**Files:**
- Create: `Vela/Models/VelaModels.swift`
- Create: `Vela/Models/DefaultCategories.swift`
- Create: `Vela/Services/BudgetPeriod.swift`
- Test: `VelaTests/BudgetPeriodTests.swift`

**Interfaces:**
- Consumes: Foundation, SwiftData.
- Produces:
  - Enums (`String, Codable, CaseIterable, Sendable`): `TransactionType` (`.expense`, `.income`), `PaymentMethod` (`.bankTransfer`, `.applePay`, `.cash`, `.other`), `BillCycle` (`.monthly`, `.quarterly`, `.yearly`, `.oneTime`, `.installment`), `BillStatus` (`.overdue`, `.dueSoon`, `.upcoming`, `.paid`, `.completed`), `BudgetSourceMode` (`.fixedBudget`, `.periodIncome`).
  - SwiftData `@Model` classes: `Category`, `Transaction`, `Bill`, `BillPayment`, `SavingsGoal`, `SavingsContribution`, `BudgetSettings` (fields matching the plan header above).
  - `DefaultCategories.seed(into context: ModelContext)` (idempotent — inserts 8 expense + 3 income monochrome SF Symbol categories from the spec only if no default categories exist).
  - `struct BudgetPeriod: Equatable, Sendable { let start: Date; let endExclusive: Date; let totalDays: Int; static func current(for date: Date, startDay: Int, calendar: Calendar = .current) -> BudgetPeriod; func remainingDays(from today: Date, calendar: Calendar = .current) -> Int; func contains(_ date: Date) -> Bool }`.

- [ ] **Step 1: Write failing `VelaTests/BudgetPeriodTests.swift`**
  Include tests:
  - `testCalendarMonthPeriod()`: `startDay = 1`, date `2026-12-15` -> `start = 2026-12-01`, `endExclusive = 2027-01-01`, `totalDays = 31`, `remainingDays(from: 2026-12-15) = 17` (inclusive of today).
  - `testCustomPaydayWindow()`: `startDay = 25`, date `2026-12-15` -> `2026-11-25` to `2026-12-25` (`totalDays = 30`, `remainingDays = 10`); date `2026-12-25` -> `2026-12-25` to `2027-01-25`.
  - `testPaydayClampingOnShortMonths()` (**Review Focus #1**): `startDay = 31` on `2026-02-15` -> `start = 2026-01-31`, `endExclusive = 2026-02-28`, `totalDays = 28`; on leap year `2028-02-15` -> `endExclusive = 2028-02-29`, `totalDays = 29`; on `2026-04-15` -> `endExclusive = 2026-04-30`.
  - `testRemainingDaysClampsToMinimumOne()`: date on last day of period returns `1`; date past `endExclusive` returns `1`.

- [ ] **Step 2: Implement `Vela/Models/VelaModels.swift` and `Vela/Models/DefaultCategories.swift`**
  Exact default categories from spec:
  - Expense: `Ăn uống` (`fork.knife`), `Di chuyển` (`car.fill`), `Mua sắm` (`bag`), `Hóa đơn & Nhà cửa` (`house`), `Giải trí` (`play.square`), `Sức khỏe` (`heart`), `Giáo dục` (`book`), `Khác` (`circle.grid.2x2`).
  - Income: `Lương` (`banknote`), `Thưởng` (`gift`), `Hoàn tiền` (`arrow.down.left.circle`).
  - Note: `@Model` stores enum raw strings (with computed typed properties) for maximum SwiftData predicate compatibility and clean Codable backup.

- [ ] **Step 3: Implement `Vela/Services/BudgetPeriod.swift`**
  Clamp `startDay` to `1...31` and clamp per-month anchor day to `min(clampedStartDay, daysInMonth)` so short months and leap years never overflow into the next month.

- [ ] **Step 4: Verify CI test command reference & commit**
  CI command: `xcodebuild test -project Vela.xcodeproj -scheme Vela -only-testing:VelaTests/BudgetPeriodTests CODE_SIGNING_ALLOWED=NO`.
  Commit: `feat: add SwiftData models, default categories, and BudgetPeriod`

---

### Task 3: `CashflowEngine` (Safe-to-Spend, Burn-Rate Forecast & Bill Rollover)

**Files:**
- Create: `Vela/Services/CashflowEngine.swift`
- Test: `VelaTests/CashflowEngineTests.swift`

**Interfaces:**
- Consumes: `VelaModels.swift`, `BudgetPeriod.swift`.
- Produces:
  - `enum BurnPace: String, Equatable, Sendable { case good, fast, risk }`
  - `struct CashflowSnapshot: Equatable, Sendable` (`period`, `sourceAmount`, `spentBeforeToday`, `variableSpentToday`, `billPaidToday`, `totalDepositedInPeriod`, `reservedBills`, `reservedGoals`, `availableStartOfToday`, `dailyBaseline`, `safeToSpendToday`, `isOverTodayPace`, `isOverPeriodBudget`, `remainingDays`, `elapsedRatio`).
  - `struct BurnRateForecast: Equatable, Sendable` (`pace`, `dailyBurnRate`, `projectedEndBalance`, `actualSeries: [ChartPoint]`, `baselineSeries: [ChartPoint]`).
  - `struct ChartPoint: Equatable, Sendable { let date: Date; let value: Int64 }`.
  - `struct BillSnapshot: Equatable, Sendable { let billID: UUID; let status: BillStatus; let daysUntilDue: Int }`.
  - `enum CashflowEngine` with `snapshot(...)`, `forecast(...)`, and `billStatus(for:in:now:dueSoonWindowDays:calendar:)`.
  - `enum BillRollover` with `applyPayment(to:actualAmount:paidDate:linkedTransactionID:calendar:) -> BillPayment` and `advanceDate(_:cycle:calendar:) -> Date`.

- [ ] **Step 1: Write failing `VelaTests/CashflowEngineTests.swift`**
  Pin exact spec formula and edge cases:
  - `testSafeToSpendDropsImmediatelyOnTodaysSpend()`: budget `1_000_000`, `10` days left, zero bills/goals, spend `60_000` today -> `dailyBaseline = 100_000`, `safeToSpendToday = 40_000`, `isOverTodayPace = false`, `isOverPeriodBudget = false`.
  - `testOverTodayPaceWithoutPeriodDeficit()` (**Review Focus #2**): same setup, spend `120_000` today -> `safeToSpendToday = -20_000`, `isOverTodayPace = true`, `isOverPeriodBudget = false`.
  - `testOverPeriodBudget()`: spent + reserved exceeds `sourceAmount` -> `availableStartOfToday < 0`, `isOverPeriodBudget = true`.
  - `testFinalDaySafeToSpend()` (**Review Focus #2**): `remainingDays = 1`, `availableStartOfToday = 420_000`, today variable spend `55_000` -> `dailyBaseline = 420_000`, `safeToSpendToday = 365_000` (no division by zero).
  - `testBillPaymentTodayDoesNotDoubleDeductFromTodayAllowance()`: bill paid today (`linkedBillID != nil`) is excluded from `variableSpentToday`; unpaid bills in period (plus overdue bills from earlier periods) are summed into `reservedBills`.
  - `testSavingsGoalDepositPreventsDoubleCountingAndClampsExcess()` (**Review Focus #3**): `plannedPerPeriod = 2_000_000`:
    - Deposit `1_000_000` -> `reservedGoals = 1_000_000`, `totalDepositedInPeriod = 1_000_000` (total impact = `2_000_000`).
    - Deposit `2_500_000` -> `reservedGoals = 0` (clamped, never `-500_000`), `totalDepositedInPeriod = 2_500_000`.
  - `testNonMonthlyBillReservedOnlyInDuePeriod()`: yearly bill due in March is not reserved during December period; quarterly bill due in December reserves full amount in December.
  - `testOverdueRecurringBillHoldsUntilPaidThenAdvances()`: unpaid bill past period start keeps `status = .overdue`; calling `BillRollover.applyPayment(...)` creates `BillPayment` and advances `nextDueDate` by 1 month; installment `12/12` sets `isCompleted = true` and `status = .completed`.
  - `testForecastBurnPaceThresholds()`: checks `.good` (projected surplus `>= 0` and burn `<= 1.05x` baseline), `.fast` (`1.05x–1.2x`), `.risk` (projected deficit `< 0`).

- [ ] **Step 2: Implement `Vela/Services/CashflowEngine.swift`**
  Exact formula from spec section 5.4.C:
  - `sourceAmount` = `settings.sourceMode == .fixedBudget ? settings.monthlyBudgetAmount : sum(income in period)`.
  - `reservedBills` = sum `expectedAmount` of incomplete bills where `nextDueDate < period.endExclusive` (covers overdue bills carried over + unpaid bills due in this period) and not already paid for that due date.
  - `reservedGoals` = sum `max(0, goal.plannedPerPeriod - depositedInPeriod(for: goal))`.
  - `availableStartOfToday = sourceAmount - spentBeforeToday - totalDepositedInPeriod - reservedBills - reservedGoals`.
  - `dailyBaseline = availableStartOfToday / Int64(remainingDays)`.
  - `safeToSpendToday = dailyBaseline - variableSpentToday`.
  - `BillRollover.applyPayment` appends `BillPayment`, increments `installmentCurrent` (marking `isCompleted = true` when `>= installmentTotal`), sets `isCompleted = true` for `.oneTime`, or advances `nextDueDate` using calendar-clamped `.month(1)` / `.month(3)` / `.year(1)`.

- [ ] **Step 3: Verify CI test command reference & commit**
  CI command: `xcodebuild test -project Vela.xcodeproj -scheme Vela -only-testing:VelaTests/CashflowEngineTests CODE_SIGNING_ALLOWED=NO`.
  Commit: `feat: implement CashflowEngine, BurnRateForecast, and BillRollover`

---

### Task 4: Hybrid Vietnamese Parsing Pipeline, OCR, Keychain & `BillMatcher`

**Files:**
- Create: `Vela/Services/KeychainService.swift`
- Create: `Vela/Services/OCRService.swift`
- Create: `Vela/Services/Parsers/TransactionParsingService.swift`
- Create: `Vela/Services/Parsers/VietnameseRegexParser.swift`
- Create: `Vela/Services/Parsers/FoundationModelParser.swift`
- Create: `Vela/Services/Parsers/GeminiAPIParser.swift`
- Create: `Vela/Services/BillMatcher.swift`
- Test: `VelaTests/TransactionParserTests.swift`
- Test: `VelaTests/BillMatcherTests.swift`

**Interfaces:**
- Consumes: `VelaModels.swift`, `BudgetPeriod.swift`.
- Produces:
  - `enum ParserSource: String, Equatable, Sendable { case gemini, appleIntelligence, offlineHeuristic }`
  - `struct ParsedTransaction: Equatable, Sendable { var amount: Int64?; var note: String; var date: Date; var type: TransactionType; var paymentMethod: PaymentMethod; var suggestedCategoryName: String?; var confidence: Double; var source: ParserSource }`
  - `protocol TransactionParsingService: Sendable { func parse(text: String, defaultMethod: PaymentMethod, referenceDate: Date, availableCategories: [String]) async throws -> ParsedTransaction }`
  - `final class HybridTransactionParser: TransactionParsingService` (priority: Gemini if enabled + Keychain key present -> Apple `FoundationModels` if available -> `VietnameseRegexParser` fallback).
  - `final class KeychainService: Sendable` (`saveGeminiAPIKey(_:)`, `loadGeminiAPIKey() -> String?`, `deleteGeminiAPIKey()`).
  - `final class OCRService: Sendable` (`recognizeText(from imageData: Data) async throws -> String` using `VNRecognizeTextRequest` with `recognitionLanguages = ["vi-VN", "en-US"]`, `.accurate`).
  - `struct BillMatchCandidate: Equatable, Sendable { let billID: UUID; let billName: String; let expectedAmount: Int64; let score: Double }`.
  - `enum BillMatcher { static func bestMatch(for parsed: ParsedTransaction, bills: [Bill], in period: BudgetPeriod, now: Date) -> BillMatchCandidate? }`.

- [ ] **Step 1: Write failing `VelaTests/TransactionParserTests.swift` and `VelaTests/BillMatcherTests.swift`**
  - `TransactionParserTests`:
    - Quick NL inputs: `"cà phê sáng 45k"` -> `45_000`, `"Cà phê sáng"`, `.expense`, `"Ăn uống"`; `"đổ xăng 80k"` -> `80_000`, `"Di chuyển"`; `"nhận thưởng 2tr"` -> `2_000_000`, `.income`, `"Thưởng"`; `"siêu thị 320.000"` -> `320_000`, `"Mua sắm"`.
    - Multi-bank VN OCR noise (**Review Focus #4**):
      - Vietcombank receipt with `"Số tài khoản: 0071001234567"`, `"Mã giao dịch: 2312202699123"`, `"Ngày: 23/12/2026"`, `"Phí: 0 VND"`, `"Số tiền: - 650,000 VND"`, `"Nội dung: Thanh toan tien dien EVN"` -> extracts `650_000`, `.expense`, `.bankTransfer` (NOT account number, ref ID, date, or `0 VND` fee).
      - Techcombank `"Chuyển khoản thành công"`, `"1.250.000 đ"`, `"Nội dung: Tien nha thang 12"` -> `1_250_000`.
      - MBBank `"+22,000,000 VND"`, `"LUONG THANG 12"` -> `22_000_000`, `.income`.
      - MoMo `"Giao dịch thành công"`, `"59.000đ"`, `"iCloud+"` -> `59_000`.
    - Hybrid fallback test: mock failing Gemini + unavailable FoundationModels cleanly falls back to `VietnameseRegexParser` with `source == .offlineHeuristic`.
  - `BillMatcherTests`:
    - Exact amount + keyword match (`"Thanh toan tien dien EVN"`, `650_000`) returns `Tiền điện EVN` with score `>= 0.8`.
    - Variable amount bill (`isVariableAmount = true`, `EVN`, expected `650_000`, actual `712_000`) still matches on strong keyword.
    - Non-matching coffee expense (`"cà phê sáng 45k"`) returns `nil`.
    - Completed or already-paid bills are never returned.

- [ ] **Step 2: Implement `KeychainService.swift`, `OCRService.swift`, and `TransactionParsingService.swift`**
  `KeychainService` uses `Security` (`SecItemAdd`/`SecItemCopyMatching`/`SecItemDelete`) with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.

- [ ] **Step 3: Implement `VietnameseRegexParser.swift`**
  Filter out account/reference numbers (`>= 9` consecutive digits without separator), date strings (`dd/MM/yyyy`), and explicit zero-fee lines (`phí.*0`). Prioritize amounts near labels (`số tiền`, `tổng cộng`, `thanh toán`) or carrying explicit currency suffixes (`vnd`, `đ`, `₫`, `k`, `tr`, `triệu`). Map Vietnamese keywords to default categories.

- [ ] **Step 4: Implement `FoundationModelParser.swift` and `GeminiAPIParser.swift`**
  Wrap `import FoundationModels` in `#if canImport(FoundationModels)` + runtime `SystemLanguageModel.default.availability == .available` check so the project compiles cleanly on any iOS 26+ SDK and falls back gracefully on non-Apple-Intelligence devices. `GeminiAPIParser` posts structured JSON prompt via `URLSession` (`timeoutInterval = 12`) using the Keychain key (`x-goog-api-key` header) and strict JSON decoding.

- [ ] **Step 5: Implement `BillMatcher.swift`**
  Score unpaid incomplete bills with `nextDueDate < period.endExclusive`: keyword overlap (0.55) + amount proximity (0.45; relaxed window for `isVariableAmount`). Threshold `>= 0.55`.

- [ ] **Step 6: Verify CI test command reference & commit**
  CI command: `xcodebuild test -project Vela.xcodeproj -scheme Vela -only-testing:VelaTests/TransactionParserTests -only-testing:VelaTests/BillMatcherTests CODE_SIGNING_ALLOWED=NO`.
  Commit: `feat: add hybrid Vietnamese parser, Vision OCR, Keychain, and BillMatcher`

---

### Task 5: Backup/Restore (JSON & CSV), Local Notifications & App Intents

**Files:**
- Create: `Vela/Services/BackupService.swift`
- Create: `Vela/Services/NotificationService.swift`
- Create: `Vela/Intents/VelaAppIntents.swift`
- Test: `VelaTests/BackupServiceTests.swift`

**Interfaces:**
- Consumes: `VelaModels.swift`, `TransactionParsingService.swift`, `CashflowEngine.swift`, `OCRService.swift`, `BillMatcher.swift`.
- Produces:
  - `enum BackupError: Error, Equatable { case unsupportedSchemaVersion(Int); case corruptedData }`
  - `struct BackupPayload: Codable, Equatable, Sendable { static let currentSchemaVersion = 1; ... }`
  - `enum BackupService { static func exportJSON(context: ModelContext) throws -> Data; static func importJSON(_ data: Data, into context: ModelContext) throws; static func exportCSV(transactions: [Transaction]) -> String }`.
  - `enum NotificationService { static func requestAuthorization() async -> Bool; static func rescheduleBillReminders(for bills: [Bill], now: Date); static func sendQuickLogNotification(amount: Int64, note: String, isIncome: Bool) }`.
  - `struct LogApplePayTransactionIntent: AppIntent` (params: `amount: Double`, `merchant: String`, `cardName: String?`).
  - `struct ScanBankReceiptIntent: AppIntent` (param: `image: IntentFile`; runs OCR -> Hybrid parser -> optional bill match -> saves if `autoSaveShortcuts` enabled, else stages pending draft).
  - `struct VelaShortcuts: AppShortcutsProvider`.

- [ ] **Step 1: Write failing `VelaTests/BackupServiceTests.swift`**
  - `testRoundTripPreservesAllRelationships()` (**Review Focus #5**): populate an in-memory `ModelContainer` with categories, transactions (including linked bill payment), bills, `BillPayment`, `SavingsGoal`, `SavingsContribution`, and `BudgetSettings`. Export JSON -> import into a second fresh in-memory container (pre-seeded with `DefaultCategories`). Assert exact counts match, category/goal/bill relationships survive, and default categories are NOT duplicated.
  - `testCorruptJSONLeavesExistingDataUntouched()` (**Review Focus #5**): import invalid bytes and valid JSON with `schemaVersion: 99`. Assert `BackupError` is thrown and existing transactions/bills remain intact.
  - `testBackupExcludesAPIKey()` (**Review Focus #5**): assert serialized JSON string contains no `apiKey`, `geminiKey`, or `AIza` token field.
  - `testCSVExportEscapesCommasAndVietnameseDiacritics()`: verify RFC-4180 quoting and UTF-8 headers.

- [ ] **Step 2: Implement `BackupService.swift`**
  Decode and validate `schemaVersion == 1` before touching `ModelContext`. On import, clear existing Vela records and insert decoded records linking UUID references cleanly. Never touch `KeychainService`.

- [ ] **Step 3: Implement `NotificationService.swift`**
  Schedule up to 2 local notifications per unpaid incomplete bill (`reminderDaysBefore` days before due at `09:00`, and due date at `08:30`); cancel stale bill identifiers before rescheduling. Skip silently when permission is denied.

- [ ] **Step 4: Implement `Vela/Intents/VelaAppIntents.swift`**
  Both intents run inside the main app target (0 extra App IDs). Register `VelaShortcuts` with Vietnamese phrases for Shortcuts app discovery. Save `Transaction` via shared SwiftData `ModelContainer`, call `NotificationService.sendQuickLogNotification(...)`, and return a crisp Vietnamese dialog (`"Đã ghi -65.000 ₫ tại Highlands Coffee"`).

- [ ] **Step 5: Verify CI test command reference & commit**
  CI command: `xcodebuild test -project Vela.xcodeproj -scheme Vela -only-testing:VelaTests/BackupServiceTests CODE_SIGNING_ALLOWED=NO`.
  Commit: `feat: add JSON/CSV backup, local bill notifications, and App Intents`

---

### Task 6: Design System, `VNDFormatter`, Native Liquid Glass Chrome & Root Shell

**Files:**
- Create: `Vela/App/Theme/DesignTokens.swift`
- Create: `Vela/App/Theme/VNDFormatter.swift`
- Create: `Vela/App/Theme/LiquidGlassChrome.swift`
- Create: `Vela/App/ContentView.swift`
- Modify: `Vela/App/VelaApp.swift`
- Test: `VelaTests/VNDFormatterTests.swift`

**Interfaces:**
- Consumes: `VelaModels.swift`, `DefaultCategories.swift`, `DESIGN.md` verbatim hex tokens.
- Produces:
  - `enum VelaColor` (adaptive `Color` tokens matching Dark & Light tables in `DESIGN.md`).
  - `enum VelaSpacing` (`screenMargin = 20`, `heroPadding = 24`, `sectionGap = 24`, `rowPaddingV = 14`, `tabBarClearance = 112`).
  - `enum VelaRadius` (`hero = 24`, `card = 18`, `inset = 16`, `iconWell = 10`).
  - `enum VNDFormatter { static func format(_ amount: Int64, includeSymbol: Bool = true, showPlus: Bool = false) -> String; static func formatCompact(_ amount: Int64) -> String; static func parseAmount(_ raw: String) -> Int64? }`.
  - `struct VNDAmountText: View` (native SF Pro + `.monospacedDigit()`, delicate `0.62em` / `0.62` opacity `₫`).
  - `struct VelaCard<Content: View>: View` (opaque Layer 1 surface + 1px hairline border).
  - `struct MonochromeIconWell: View` (`36x36pt`, `cornerRadius: 10`, monochrome SF Symbol).
  - `struct VelaFloatingTabBar: View` (Liquid Glass 4-tab capsule `Tổng quan`, `Giao dịch`, `Hóa đơn`, `Phân tích` + detached `62x62pt` circular `+` Quick Capture button, `accessibilityReduceTransparency` fallback).
  - `struct GlassCircleButton: View` (`44x44pt` Liquid Glass circular icon button).
  - `enum VelaTab: CaseIterable { case home, activity, bills, insights }`.

- [ ] **Step 1: Write failing `VelaTests/VNDFormatterTests.swift`**
  Test `format(420_000)` == `"420.000 ₫"`, `format(-55_000)` == `"-55.000 ₫"`, `format(22_000_000, showPlus: true)` == `"+22.000.000 ₫"`, `formatCompact(3_780_000)` == `"3,78tr"`, `formatCompact(285_000)` == `"285k"`, `parseAmount("45k")` == `45_000`, `parseAmount("1,2tr")` == `1_200_000`, `parseAmount("420.000")` == `420_000`, `parseAmount("")` == `nil`.

- [ ] **Step 2: Implement `DesignTokens.swift`, `VNDFormatter.swift`, and `LiquidGlassChrome.swift`**
  Use iOS 26 native `.glassEffect(.regular, in: Capsule())` / `GlassEffectContainer` when `!reduceTransparency`, switching cleanly to solid opaque `#1C1E24` (Dark) / `#FFFFFF` (Light) + `1px` hairline border when `reduceTransparency == true`. Restrict font weights to `.regular`, `.medium`, `.semibold`.

- [ ] **Step 3: Implement `ContentView.swift` and update `VelaApp.swift`**
  - `VelaApp` builds shared `ModelContainer`, seeds `DefaultCategories` and initial `BudgetSettings` once, requests notification permission non-blockingly, and shows a minimal Face ID lock overlay when `appLockEnabled == true` on scene `.background` -> `.active`.
  - `ContentView` mounts the 4 tabs inside a custom container with `VelaFloatingTabBar` anchored `24pt` above bottom edge (`20pt` side margins), presents `QuickCaptureSheet` from the detached `+` button, and opens `SettingsView` from Home's gear button.

- [ ] **Step 4: Commit**
  Commit: `feat: add Liquid Glass design system, VNDFormatter, and root tab shell`

---

### Task 7: Home (`Tổng quan`) & Quick Capture (`Ghi nhanh`) Features

**Files:**
- Create: `Vela/Features/Home/HomeView.swift`
- Create: `Vela/Features/Transactions/QuickCaptureViewModel.swift`
- Create: `Vela/Features/Transactions/QuickCaptureSheet.swift`

**Interfaces:**
- Consumes: `CashflowEngine`, `HybridTransactionParser`, `OCRService`, `BillMatcher`, `BillRollover`, `DesignTokens`, `VNDFormatter`, `LiquidGlassChrome`.
- Produces:
  - `HomeView(onOpenSettings: () -> Void, onShowAllBills: () -> Void, onSelectBill: (Bill) -> Void)` (pixel parity with Stitch `node_7909627391532677041` Dark & `node_10446720764029372402` Light).
  - `QuickCaptureSheet(initialText: String? = nil)` + `@Observable @MainActor final class QuickCaptureViewModel` (pixel parity with Stitch `node_7385094999900764346`).

- [ ] **Step 1: Implement `HomeView.swift`**
  - Top bar: `Vela` wordmark + compact `Th.<M>` pill + `GlassCircleButton` (`gearshape`).
  - Hero `VelaCard` (`24pt` padding, `24pt` radius): `Hôm nay` (left) + `Nhịp tốt` / `Hơi nhanh` / `Cảnh báo` status pill (right); large `VNDAmountText` (`42pt`, refined `₫`); 1-line subtitle (`"Còn 3,78tr · 9 ngày"`, or over-pace / over-budget wording when negative); slim `6pt` gold progress track.
  - `Sắp đóng` + `Tất cả` link: up to 2 upcoming/overdue bills with monochrome icon well, short countdown (`Còn 2 ngày` / `Quá hạn`), tabular amount, subtle chevron `›` (no heavy `Đóng` text pills).
  - `Gần đây`: up to 3 recent transactions with payment-method-only subtitle (`Apple Pay`, `Chuyển khoản`, `Tiền mặt`).
  - Generous `24pt` section spacing and `112pt` bottom scroll clearance.

- [ ] **Step 2: Implement `QuickCaptureViewModel.swift` and `QuickCaptureSheet.swift`**
  - Frosted Liquid Glass bottom sheet (`32pt` top radius, drag indicator, header `Ghi nhanh` + close `xmark`).
  - Two compact top chips: `Quét bill` (action sheet choosing `PhotosPicker` or Paste from `UIPasteboard.general.image`) and `Apple Pay` (opens `ShortcutsGuideView` hint).
  - Spotlight-style input (`#1B1E23`, subtle accent border ring) debouncing live calls to `HybridTransactionParser` (`250ms` for typed NL, immediate for OCR).
  - One calm preview card (NO 5-row form table): large `VNDAmountText` (`32pt`), parsed title, and 2 tappable monochrome chips (`[icon] <Category>`, `<PaymentMethod>`). Omit `"Khớp hóa đơn: Không"`; show a single compact gold match pill **only** when `BillMatcher.bestMatch(...)` returns a candidate (tapping links payment and invokes `BillRollover.applyPayment(...)` on save).
  - Single full-width primary capsule button `Lưu` (`52pt`, gold fill).

- [ ] **Step 3: Commit**
  Commit: `feat: implement HomeView and QuickCaptureSheet with OCR and bill match`

---

### Task 8: Bills (`Hóa đơn`) & Activity (`Giao dịch`) Features

**Files:**
- Create: `Vela/Features/Bills/BillsView.swift`
- Create: `Vela/Features/Bills/BillFormSheet.swift`
- Create: `Vela/Features/Bills/PayBillSheet.swift`
- Create: `Vela/Features/Transactions/ActivityView.swift`
- Create: `Vela/Features/Transactions/TransactionDetailSheet.swift`

**Interfaces:**
- Consumes: `CashflowEngine`, `BillRollover`, `NotificationService`, `DesignTokens`, `VNDFormatter`, `LiquidGlassChrome`.
- Produces:
  - `BillsView()` (Stitch `node_9320938538374135230` parity).
  - `BillFormSheet(editingBill: Bill? = nil)`.
  - `PayBillSheet(bill: Bill)`.
  - `ActivityView()` (Stitch `node_6737695953340461124` parity).
  - `TransactionDetailSheet(transaction: Transaction)`.

- [ ] **Step 1: Implement `BillsView.swift`, `BillFormSheet.swift`, and `PayBillSheet.swift`**
  - Top bar: `Hóa đơn` (`28pt` semibold) + circular Liquid Glass `+` button (`44x44pt`).
  - Liquid Glass segmented filter: `Sắp đóng` | `Đã đóng` | `Tất cả`.
  - Summary `VelaCard`: `Còn lại` + `<paid>/<total> đã đóng` pill, large `VNDAmountText` (`26pt`), slim progress bar (`paid/total`).
  - `Sắp đóng` rows: short countdown (`2 ngày` amber, `Quá hạn` coral, `Kỳ 4/12` muted), tabular amount, minimal `24x24pt` circular check-ring button (`44x44pt` hit frame) that opens `PayBillSheet` (allows editing actual amount for variable bills like EVN electricity, creates linked `Transaction`, calls `BillRollover.applyPayment(...)`, and reschedules local notifications).
  - `Đã đóng` rows: due date paid (`05/12`), amount, emerald checkmark.
  - `BillFormSheet`: name, expected amount, variable toggle, category picker, cycle (`monthly`, `quarterly`, `yearly`, `oneTime`, `installment` with `total`), next due date, reminder days before, keywords.

- [ ] **Step 2: Implement `ActivityView.swift` and `TransactionDetailSheet.swift`**
  - Top bar: `Giao dịch` (`28pt` semibold) + circular Liquid Glass search button (toggles inline search bar).
  - Filter pills: `Tất cả` | `Chuyển khoản` | `Apple Pay`.
  - Compact 1-row summary `VelaCard`: `Chi <compact>` | `Thu +<compact>`.
  - Date-grouped `VelaCard` lists (`Hôm nay`, `Hôm qua`, `dd/MM`) scoped cleanly with **single-fact subtitles** (`Apple Pay`, `Chuyển khoản`, `✓ Hóa đơn` — never repeating category names).
  - Tap opens `TransactionDetailSheet` (edit amount, note, category, method, date, or delete with confirmation).

- [ ] **Step 3: Commit**
  Commit: `feat: implement BillsView, ActivityView, and supporting sheets`

---

### Task 9: Insights & Goals (`Phân tích & Mục tiêu`) & Settings (`Cài đặt`) Features

**Files:**
- Create: `Vela/Features/Insights/InsightsView.swift`
- Create: `Vela/Features/Insights/GoalFormSheet.swift`
- Create: `Vela/Features/Insights/GoalDepositSheet.swift`
- Create: `Vela/Features/Settings/SettingsView.swift`
- Create: `Vela/Features/Settings/ShortcutsGuideView.swift`

**Interfaces:**
- Consumes: `CashflowEngine`, `BackupService`, `KeychainService`, `NotificationService`, `DesignTokens`, `VNDFormatter`, `LiquidGlassChrome`.
- Produces:
  - `InsightsView()` (Stitch `node_14422198215535263089` parity).
  - `GoalFormSheet(editingGoal: SavingsGoal? = nil)` and `GoalDepositSheet(goal: SavingsGoal)`.
  - `SettingsView()` and `ShortcutsGuideView()`.

- [ ] **Step 1: Implement `InsightsView.swift`, `GoalFormSheet.swift`, and `GoalDepositSheet.swift`**
  - Top bar: `Phân tích` (`28pt` semibold) + compact `Th.<M>` pill.
  - Forecast `VelaCard`: `Dự kiến dư` (or `Dự kiến thiếu`) + pace pill (`Nhịp tốt` / `Hơi nhanh` / `Nguy cơ hụt`), large `VNDAmountText` (`28pt`) + inline compact burn rate (`285k/ngày`), **Swift Charts** dual line chart (`LineMark` solid gold actual vs dashed neutral safe baseline, subtle area fade, 3 sparse x-axis ticks, tiny inline dot legend `Thực tế · An toàn`).
  - Category card (`Chi tiêu`): 4 slim rounded horizontal bars in warm-gold -> neutral tonal ramp (`#D4A853`, `#A1A1AA`, `#71717A`, `#52525B` Dark; `#A16207`, `#57534E`, `#78716C`, `#A8A29E` Light) with compact right-aligned `<pct>% <compact>`.
  - Goals card (`Mục tiêu`): spacious rows showing goal name + `<pct>%`, `<saved> / <target>` compact ratio, thin bar, and minimal circular `+` icon button (`34x34pt` visual, `44x44pt` hit area) opening `GoalDepositSheet` (writes `SavingsContribution`, never `Transaction`).

- [ ] **Step 2: Implement `SettingsView.swift` and `ShortcutsGuideView.swift`**
  - Ngân sách: `BudgetSourceMode` (`Ngân sách cố định` / `Theo thu nhập kỳ`), monthly amount, custom payday (`1...31`), due-soon window (`3...14` days).
  - Thông minh (AI & OCR): live Apple Intelligence availability badge (`FoundationModels`), Gemini toggle + SecureField API key saved strictly via `KeychainService`, `autoSaveShortcuts` toggle.
  - Tự động hóa: link to `ShortcutsGuideView` with clear step-by-step Vietnamese instructions for (1) Apple Pay Automation -> `LogApplePayTransactionIntent` and (2) Share Sheet / Back Tap screenshot -> `ScanBankReceiptIntent`.
  - Dữ liệu & Bảo mật: JSON Backup export (`ShareLink`), JSON Restore (`fileImporter` calling `BackupService.importJSON` with alert feedback), CSV export (`ShareLink`), Face ID app lock toggle.
  - Danh mục: manage custom/hidden monochrome categories (SF Symbols picker).

- [ ] **Step 3: Final verification & commit**
  - Verify all files exist in the expected directory layout and zero forbidden strings (emojis in UI chrome, purple/violet hexes, `Inter`, `UserDefaults` API keys) appear in `Vela/`.
  - Commit: `feat: implement InsightsView, Goals, and Settings with backup and Shortcuts guide`
  - Note clearly for the user that pushing `main` to GitHub triggers `.github/workflows/build-ios.yml` on `macos-latest` to run `VelaTests` and produce the downloadable `Vela.ipa` artifact.

---

## Self-Review Checklist (Completed)

1. **Spec coverage:** Safe-to-Spend (Task 3, 7), custom payday period alignment (Task 2, 3, 9), overdue bill retention & installment rollover (Task 3, 8), variable bill actual-amount override (Task 8), `SavingsContribution` isolation (Task 2, 3, 9), Vision OCR + 3-tier hybrid parser + Keychain (Task 4, 9), `BillMatcher` (Task 4, 7), Apple Pay & receipt App Intents (Task 5, 9), Local Notifications (Task 5, 8), JSON Backup/Restore & CSV (Task 5, 9), Face ID lock (Task 6, 9), Liquid Glass chrome & reduced transparency/motion (Task 6), 1 App ID + XcodeGen + GitHub Actions `.ipa` (Task 1), 6 Stitch screens parity (Tasks 7–9). Zero gaps.
2. **Step scan:** Every step specifies exact files, types, signatures, and values from the spec/`DESIGN.md` with no vague placeholders or code dumps.
3. **Type consistency:** `BudgetPeriod`, `CashflowEngine`, `BillRollover`, `ParsedTransaction`, `HybridTransactionParser`, `BillMatcher`, `BackupService`, `NotificationService`, `VNDFormatter`, `VelaColor`, `VelaCard`, `VelaFloatingTabBar` names match verbatim across all 9 tasks.
4. **Review Focus:** All 5 failure modes pinned to explicit tests in Tasks 2, 3, 4, and 5.
5. **Proportion:** Concise task contract aligned with spec size.

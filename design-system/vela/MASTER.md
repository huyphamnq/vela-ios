# Design System Master File — Vela

> **Single Source of Truth:** Refined from the UI/UX Pro Max baseline (`personal finance ios app liquid glass minimal luxury`) for native **iOS 26/27 SwiftUI + Liquid Glass**. See [DESIGN.md](../../DESIGN.md) for the complete screen blueprints and Stitch contract.

---

**Project:** Vela (iOS Personal Finance & Bills)
**Generated:** 2026-12-23
**Platform:** iOS 26+ / iOS 27.3 (`390x884` pt baseline)
**Style:** Minimalist Luxury + Apple Liquid Glass (chrome only) + Low-Text Airy Layout
**Design Dials:** Variance 3/10 (Centered / Minimal) | Motion 3/10 (Subtle native springs) | Density 3/10 (Spacious, Apple Wallet calm)

---

## Overrides from Raw Generator Output

1. **Native iOS Typography:** Replaced web serif (`Cormorant`) and chunky `Inter` fallback with native **SF Pro** (`.system(.largeTitle, design: .default/.rounded)` + `.monospacedDigit()` in SwiftUI; `-apple-system, BlinkMacSystemFont, "SF Pro Display", "SF Pro Text", "Be Vietnam Pro", sans-serif` for Stitch HTML previews). Rendered `₫` smaller/lighter (`0.62em`, `opacity: 0.62`).
2. **Low-Text Discipline:** Eliminated redundant category labels beside category icons, empty-state negative lines (`Khớp hóa đơn: Không`), and long ALL-CAPS card titles so screens breathe like Apple Wallet.
3. **Material:** Applied UI/UX Pro Max `liquid-glass` strictly to navigation chrome (floating tab bar, detached `+` button, pills, sheet shell). Content cards sit on separate opaque Layer 1 surfaces.
4. **Light Mode Contrast:** Darkened positive/caution text tokens (`#059669` -> `#047857`, `#D97706` -> `#B45309`) for WCAG `>= 4.5:1`.

---

## Color Tokens

### Dark Mode (Flagship)
| Role | Value |
|------|-------|
| Canvas | `#090A0C` |
| Opaque Card | `#131518` |
| Secondary Surface | `#1B1E23` |
| Hairline Border | `rgba(255, 255, 255, 0.08)` |
| Liquid Glass Fill | `rgba(28, 30, 36, 0.68)` |
| Text Primary | `#F5F5F4` |
| Text Secondary | `#A1A1AA` |
| Accent (Burnished Gold) | `#D4A853` (`#090A0C` on-accent) |
| Positive | `#34D399` |
| Caution / Due Soon | `#F59E0B` |
| Overdue / Destructive | `#F87171` |

### Light Mode
| Role | Value |
|------|-------|
| Canvas | `#F7F7F5` |
| Opaque Card | `#FFFFFF` |
| Secondary Surface | `#EFEFED` |
| Hairline Border | `rgba(12, 10, 9, 0.08)` |
| Liquid Glass Fill | `rgba(255, 255, 255, 0.74)` |
| Text Primary | `#0C0A09` |
| Text Secondary | `#57534E` |
| Accent (Burnished Gold) | `#A16207` (`#FFFFFF` on-accent) |
| Positive Text | `#047857` |
| Caution Text | `#B45309` |
| Overdue / Destructive | `#DC2626` |

---

## Anti-Patterns (Strict Bans)

- No chunky web fonts (`Inter`, serif display) on iOS screens.
- No giant bold underlined `₫` symbols beside hero numbers.
- No repeating category names beside category icons.
- No violet, purple, or lavender anywhere in the UI.
- No emojis as category, status, or navigation icons.
- No Liquid Glass stacked on top of Liquid Glass inside list rows.
- No more than 2 nested bordered boxes deep.

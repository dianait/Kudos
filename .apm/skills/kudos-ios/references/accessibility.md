# Accessibility in Kudos

Kudos supports VoiceOver fully and switches language at runtime. Strings for labels and hints live in `A11y` (computed properties, both `.strings` files). Accessibility identifiers are fixed English literals for UI tests.

## Rules

- Labels say what it is, not the trait: "Close", not "Close button". Kudo cards include the kudo text and date.
- `.accessibilityElement()` or `children: .ignore` replaces the children: set label, value **and traits** yourself. The jar lost its button trait this way (#113).
- Prefer `Button` to `onTapGesture`; if a gesture is unavoidable, add `.isButton` and a label.
- Hints only when the label and trait don't make the action clear.
- Never `.accessibilityHidden(true)` on something interactive. Decorative views (splash, confetti, sticker art) are hidden.
- Swipe-only interactions need an alternative: the carousel has `accessibilityAdjustableAction` (swipe up/down to move); keep it when touching `CarouselView`.
- Text uses text styles (`.font(.body)` etc.), not fixed sizes; check the largest accessibility sizes, where layouts may need to switch to vertical.
- Text on sticky colors must keep contrast (4.5:1 for body text) in light and dark; no information by color alone (areas also have a name).
- Toolbar and tab controls don't grow with Dynamic Type: use `.accessibilityShowsLargeContentViewer`.
- New animations respect Reduce Motion; translucency respects Reduce Transparency.

## Testing (on device, Diana)

VoiceOver through the main flow (add, open jar, swipe, edit, delete), Voice Control ("Tap Add"), largest text size, Increase Contrast, Reduce Motion. Then fill in the App Store **Accessibility Nutrition Labels** honestly.

Sources: [iOS Accessibility Agent Skill](https://github.com/dadederk/iOS-Accessibility-Agent-Skill) by Daniel Devesa (MIT), anti-patterns and playbook, adapted.

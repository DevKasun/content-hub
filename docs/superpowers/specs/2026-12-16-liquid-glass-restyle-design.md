# Liquid Glass restyle — design

Date: 2026-12-16 · Branch: `feature/liquid-glass`

## Intent

Content Hub was ported from an HTML web app and still looks like one: a fixed dark palette, flat bordered panels, and in-page buttons. The goal is for it to look and feel like a native macOS 27 app, using Liquid Glass where macOS itself uses it, while staying recognisably Content Hub (brand colours, the Overview's live sky).

## Goals

- Require macOS 27, built with Xcode 27.3 (SDK 27.3).
- Follow the system light/dark appearance, with an in-app override.
- A real window toolbar holds each page's main actions, rendered with system glass.
- The sidebar, toolbar and sheets use the standard system glass chrome.
- Glass on things that float: toolbars, sheets, buttons over the Overview sky, a Kanban card while it is being dragged.
- Content stays readable: lists, the calendar, cards and form fields sit on calm, solid, adaptive surfaces.

## Non-goals

- No layout or feature changes beyond moving page actions into the toolbar.
- No change to data, `state.json` format, backups, or the MCP server.
- No new pages, no redesign of the Overview sky or walkers animation.

## Anti-goals (a failure even if it builds)

- Text placed straight on glass that becomes hard to read, especially over the sky or in light mode.
- Glass on everything (every card, every tag): it turns noisy and defeats the point.
- A light mode that looks unfinished: wrong-contrast text, dark-only colours left behind, invisible borders.
- Brand colours lost or washed out.

## Constraints

- About 140 direct uses of the `Theme` palette across the views; the change has to work mostly through `Theme.swift` rather than editing every view by hand.
- `CardSurface`, `PillButtonStyle` and the `glassSurfaces` environment flag already put glass on the Overview. Their `#available(macOS 26.0, *)` checks become unnecessary.
- Kanban and calendar drag-and-drop (`.draggable` / `.dropDestination`) must keep working.
- Previews and both the default seeded state and an existing user's state must look right.

## Approaches considered

1. **Adaptive palette plus system chrome (chosen).** Turn each `Theme` colour into a light/dark-aware colour, swap the hand-drawn sidebar, sheet and button chrome for system components (toolbar, `.glassEffect`, `.buttonStyle(.glass)`/`.glassProminent`, standard sheets), and keep `CardSurface` as the one place deciding solid vs. glass. Moderate change, most of it centralised; keeps the app's identity.
2. **Glass everywhere.** Put `.glassEffect` on every card and panel over a tinted backdrop on all pages. Looks the most "glassy" in screenshots but fails the readability anti-goal and fights the system's own guidance.
3. **Swap to stock system styling.** Delete `Theme` and use only system colours and controls. Cleanest native result, but loses the brand colours and character and means touching every view.

Chosen: approach 1, agreed in conversation.

## Design

### Platform
- `project.yml`: `deploymentTarget.macOS: "27.0"`; regenerate the Xcode project with `xcodegen`. Builds use Xcode 27.3 (`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`).
- Remove the now-redundant `#available(macOS 26.0, *)` branches.
- README: requirement becomes "macOS 27+ and Xcode 27.3+".

### Appearance
- Remove the forced `.preferredColorScheme(.dark)`.
- Use the existing, currently unused `AppState.settings.theme` (`"auto" | "light" | "dark"`) as the user's choice, default `auto` (follow the system). The Backup & settings "Appearance" card gets a three-way picker (System / Light / Dark). No data-format change; backups keep round-tripping with the web app.
- `Theme` colours become dynamic (light and dark values). The dark values stay close to today's palette; light values are new, chosen to match macOS 27's light look. Where a system semantic colour fits (primary/secondary label, separator, window and control backgrounds), prefer it over a hand-picked hex.
- Brand colours and status colours (pending/working/scheduled/published) are kept; check contrast of tags and text on both appearances and adjust tints where needed.

### Window chrome
- Sidebar: the standard `NavigationSplitView` sidebar, so it gets system glass. Keep the current sections, emoji icons, counts and "Add brand" row.
- Toolbar: each page puts its primary action and secondary actions in the window toolbar instead of the page header (for example: Idea Basket → New idea; Content Tracker → New content and the board/calendar/list switch; Brand page → New idea / New content / delete brand; Overview → its quick actions). The page header keeps its title and subtitle as text.
- The detail area's background is an adaptive window background on every page except the Overview, which keeps its live sky.

### Surfaces
- `CardSurface` stays the single place that decides how a panel looks:
  - Normal pages: a solid adaptive card (subtle fill, hairline border in light mode, today's look in dark mode).
  - Overview (`glassSurfaces` on): keep the near-solid slab with a glass edge in dark mode; in light mode a near-solid light slab with the same glass edge. The point is legible content over the sky.
- `PillButtonStyle`: primary buttons use the system prominent glass button style tinted with the accent; secondary buttons use the standard glass button style. Inside sheets and forms, ordinary bordered buttons are fine where glass looks out of place.
- `ChipButtonStyle`, tags, form fields (`DarkTextField` and friends): stay solid, with adaptive colours. `DarkTextField` may keep its name or be renamed; it must look right in light mode.
- Kanban cards get a glass look only while dragged (via the drag preview); at rest they are solid cards.

### Sheets
- Editor sheets (`SheetChrome`) become standard system sheets: system background and glass, the title in the sheet, a standard close or cancel control, footer buttons with standard placement (Cancel, then the primary action, with Return triggering the primary action). Field layout inside stays the same.

## Left to the builder

- Exact light-mode hex values and which `Theme` entries map to system semantic colours.
- Which actions in each page's toolbar sit at the leading edge vs. trailing edge, and which are icons vs. labelled.
- Whether to keep `DarkTextField`'s name.
- How to verify visually (screenshots of each page in light and dark), within the limits noted in the project memory.

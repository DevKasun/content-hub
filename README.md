# Content Hub

![Content Hub](docs/screenshots/banner.png)

A native macOS app for planning content ideas, tracking them from pending to published, and keeping writing styles and prompts — across as many brands as you need. Everything is saved locally on your Mac. No account, no cloud, no network access at all.

## What it does

- **Idea Basket** — drop ideas the moment you get them, tag them by brand and topic.
- **Content Tracker** — a Kanban board (Pending → Working on it → Scheduled → Published), plus calendar and list views.
- **Brands** — each brand gets its own page with its content, ideas, writing style, and saved prompts. Add or delete brands any time.
- **Backup** — export/import a single JSON file whenever you want a copy.

![Dashboard](docs/screenshots/dashboard.png)

![Content Tracker](docs/screenshots/tracker.png)

## How to use it

1. Open the app — the sidebar has **Overview**, **Idea Basket**, **Content Tracker**, your **Brands**, and **Backup & settings**.
2. Capture an idea with **💡 New idea**, pick a brand and topic.
3. Turn it into content with **＋ New content**, then drag its card across the board as you make progress.
4. Add or remove brands from the sidebar (**＋ Add brand**, or the trash icon on a brand's page).
5. Export a backup from **Backup & settings** now and then — your data only lives on this Mac.

## Install

Requires macOS 14+ and Xcode.

```bash
git clone https://github.com/DevKasun/content-hub.git
open content-hub/ContentHub/ContentHub.xcodeproj
```

Then build and run (⌘R) in Xcode.

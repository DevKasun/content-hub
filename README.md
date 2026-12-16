# Content Hub

![Content Hub](docs/screenshots/banner.png)

A native macOS app for planning content ideas, tracking them from pending to published, and keeping writing styles and prompts — across as many brands as you need. Everything is saved locally on your Mac. No account, no cloud, and it never connects to the internet. Built-in MCP support lets AI agents like Claude work with your content too.

## What it does

- **Idea Basket** — drop ideas the moment you get them, tag them by brand and topic.
- **Content Tracker** — a Kanban board (Pending → Working on it → Scheduled → Published), plus calendar and list views.
- **Brands** — each brand gets its own page with its content, ideas, writing style, and saved prompts. Add or delete brands any time.
- **AI agents (MCP)** — a built-in MCP server lets Claude and other agents add ideas, schedule content and follow your brand styles. [Set it up](#use-it-with-ai-agents-mcp).
- **Backup** — export/import a single JSON file whenever you want a copy.

![Dashboard](docs/screenshots/dashboard.png)

![Content Tracker](docs/screenshots/tracker.png)

## How to use it

1. Open the app — the sidebar has **Overview**, **Idea Basket**, **Content Tracker**, your **Brands**, and **Backup & settings**.
2. Capture an idea with **💡 New idea**, pick a brand and topic.
3. Turn it into content with **＋ New content**, then drag its card across the board as you make progress.
4. Add or remove brands from the sidebar (**＋ Add brand**, or the trash icon on a brand's page).
5. Export a backup from **Backup & settings** now and then — your data only lives on this Mac.

## Use it with AI agents (MCP)

Content Hub has a built-in [MCP](https://modelcontextprotocol.io) server, so agents like Claude can read and edit your ideas, content, brand styles and prompts for you.

1. Open **Backup & settings** and turn on **AI agent access (MCP)**.
2. Click **Copy Claude Code command** and run it in a terminal, or **Copy JSON config** for other MCP clients.
3. Ask your agent things like "add three video ideas for DevKasun" or "what's scheduled this week?".

The server only listens on this Mac (`127.0.0.1`) and needs the token shown in settings. The app has to be open while agents use it.

## Install

Requires macOS 26+ and Xcode 26.2+.

```bash
git clone https://github.com/DevKasun/content-hub.git
open content-hub/ContentHub/ContentHub.xcodeproj
```

Then build and run (⌘R) in Xcode.

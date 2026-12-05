# Abdi Price Action Advisor (MQL5)

A modular, signal-only **MetaTrader 5** price-action analysis engine (`v5.50`) built around **Al Brooks**, **PourSamadi**, and **Ali Abdi** price-action methodologies.

> **Disclaimer:** This tool is a technical analysis and alert indicator only. It does not execute trades or manage live orders.

## Key Features
- **Modular Multi-Engine Architecture:** Separate `.mqh` engines for Pullback setups (`PullbackEngine.mqh`), V-Pattern reversals (`VPatternEngine.mqh`), and Wide Channel liquidity sweeps (`WideChannelEngine.mqh`).
- **Interactive On-Chart Dashboard:** Custom HUD (`DashboardGUI.mqh`) for live setup filtering by signal grade and real-time status monitoring.
- **Telegram Alert Integration:** Optional `WebRequest` notifications with configurable bot token and chat ID.
- **Historical Chart Marking:** Scans recent bars on initialization to visualize historical setups without spamming live alerts.

## Project Structure
```text
├── src/
│   ├── Abdi_PriceAction_Master.mq5   # Main indicator entry point
│   ├── Defines.mqh                   # Shared constants, enums, and structs
│   ├── PullbackEngine.mqh            # Tight/trend pullback detection
│   ├── VPatternEngine.mqh            # V-reversal setup detection
│   ├── WideChannelEngine.mqh         # Wide channel & liquidity hunt logic
│   └── DashboardGUI.mqh              # On-chart interactive control panel
└── docs/
    └── WinRate_Optimization_Report.md # Statistical confluence & optimization notes (FA)
```

## Installation
1. Copy the `src/` files into your MetaTrader 5 `MQL5/Indicators/AbdiPriceAction/` directory.
2. Open `Abdi_PriceAction_Master.mq5` in **MetaEditor** and compile (`F7`).
3. If using Telegram alerts, add `https://api.telegram.org` to **Tools → Options → Expert Advisors → Allow WebRequest for listed URL**.

## Tech Stack
- **Language:** MQL5 (MetaTrader 5)
- **Domain:** Algorithmic Technical Analysis, Price Action, Signal Systems

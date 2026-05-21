# 🌃 DARKALLEY

[![Flutter Version](https://img.shields.io/badge/Flutter-%3E%3D3.5.0-blue.svg)](https://flutter.dev)
[![Flame Engine](https://img.shields.io/badge/Flame-v1.24.0-orange.svg)](https://flame-engine.org)
[![Physics](https://img.shields.io/badge/Forge2D-v0.19.0-green.svg)](https://pub.dev/packages/flame_forge2d)
[![AI Integration](https://img.shields.io/badge/Gemini%20AI-2.5--Flash-purple.svg)](https://deepmind.google/technologies/gemini/)

**DARKALLEY** is a fast-paced, high-octane 2D cyberpunk platformer built with **Flutter**, **Flame**, and **Forge2D**. It features a serverless backend that integrates **Google Gemini 2.5 Flash** to drive a dynamic, adaptive **AI Director** that tailors level layout, enemy spawns, pacing, and challenges in real-time based on player performance metrics.

---

## 🕹️ Game Features

* **Adaptive AI Director:** Rather than relying on static difficulty levels, an agentic AI Director continuously analyzes player performance (kills, combo count, health history, movement velocity, and dodge/dash efficiency) to adjust spawning rates, pacing modes, and boss aggressiveness.
* **Procedural Level Generator:** Procedurally generates floor layouts, hazard placements, and checkpoint intervals tailored to how well or poorly the player is doing.
* **Multi-Phase Boss Fights:** Confront heavy cyberpunk bosses (Daemon & Mino) with AI-driven tactical behavior and dynamic minion spawning.
* **Micro-Challenge System:** Real-time generation of custom side objectives (e.g., "Survive 30 seconds without dashing" or "Achieve a 5x combo") that reward the player with instant gameplay buffs (speed, damage, health).
* **Cyberpunk Physics & Aesthetics:** Fluid movement featuring dash mechanics, wall jumps, slide-attacks, neon-infused pixel art sprites, multi-layered parallax backgrounds, and an industrial soundtrack.

---

## 🏗️ System Architecture

```mermaid
graph TD
    Client[Flutter Game Client] <-->|HTTP POST /api/director| Backend[Vercel Node.js Serverless Gateway]
    Backend <-->|Generate Content API| Gemini[Google Gemini 2.5 Flash / Vertex AI]
```

1. **Client (Flutter / Flame / Forge2D):** Manages the game loop, user inputs, physics simulation, rendering, and tracks active gameplay metrics (e.g., combo streaks, damage taken, dash count).
2. **Backend (Vercel Node.js):** Secures credentials (API keys & project numbers) and acts as an optimized, low-latency API proxy/gateway.
3. **AI Layer (Gemini 2.5 Flash):** Evaluates player metrics and generates structured game-state adjustment instructions.

---

## 📁 Repository Structure

```
├── assets/                  # Pixel art spritesheets, tilesets, and audio files
├── backend/                 # Vercel Serverless Backend Proxy (Node.js)
│   ├── api/
│   │   └── director.js      # Main API endpoint handler for Gemini integration
│   └── package.json
├── lib/                     # Game Frontend codebase (Dart)
│   ├── core/
│   │   └── config.dart      # Global gameplay variables and constants
│   ├── game/
│   │   ├── components/      # Player, enemies (Zombie, Gangster, Microwave, Bosses)
│   │   ├── models/          # Game state and metric models
│   │   ├── systems/         # Procedural Generator, AI Director interface, Challenge Manager
│   │   └── dark_alley_game.dart # Main Game loop logic
│   ├── ui/                  # Flutter overlays (HUD, Main Menu, Death/Pause Menus)
│   └── main.dart            # Flutter entry point
└── test/                    # Suite of unit and widget tests
```

---

## 🚀 Getting Started

### 1. Set Up the Backend
The backend runs as a Vercel serverless function. 

1. Navigate to the `backend/` directory:
   ```bash
   cd backend
   ```
2. Install the necessary development dependencies:
   ```bash
   npm install
   ```
3. Create a `.env` file in the `backend/` folder and supply your Google Cloud / Gemini API credentials:
   ```env
   GEMINI_API_KEY="your_api_key_here"
   USE_VERTEX="true" # Set to false if you are using Google AI Studio directly
   GOOGLE_CLOUD_PROJECT_NUMBER="your_project_number_here"
   GOOGLE_CLOUD_REGION="us-central1"
   ```
4. Start the local serverless development server:
   ```bash
   npm run start
   ```
   This will host your local gateway at `http://localhost:3000`.

### 2. Launch the Flutter Game
1. Ensure your Flutter environment is correctly configured (SDK `>= 3.5.0`).
2. Run the game, pointing it to your local or deployed backend URL via `--dart-define`:
   ```bash
   flutter run --dart-define=BACKEND_URL="http://localhost:3000"
   ```
   *(For release on mobile, build the APK/IPA pointing to your production Vercel deployment).*

---

## 🧪 Running Tests

A comprehensive suite of unit and widget tests is available under `/test` to verify UI, audio assets, and the offline fallback AI director behaviors. Run them using:

```bash
flutter test
```

# StrategyQuest — Systems Index

**Last Updated**: 2026-04-06 (Pre-match Setup ✅ Approved)
**Status**: TIER 1 COMPLETE ✅ (3/3) | TIER 2 COMPLETE ✅ (4/4 approved) | TIER 3 COMPLETE ✅ (5/5 approved) | TIER 4 COMPLETE ✅ (6/6 approved) | Additional COMPLETE ✅ (3/3 approved)

---

## Overview

StrategyQuest requires **18 systems** across categories for full implementation.

| Category | Count |
|----------|-------|
| Core Gameplay | 6 |
| World & Map | 2 |
| Game State | 4 |
| Networking & Data | 2 |
| Presentation | 2 |
| Features & Safety | 2 |
| **TOTAL** | **18** |

---

## Systems Enumeration

### Core Gameplay (6)

1. **Quiz System** - Question delivery, answer validation, 30s timer (MVP)
2. **Resource Management** - Track gỗ/đá/sắt/vàng, income, spending (MVP)
3. **Chiếm Đóng Lâu Đài** - Castle ownership, defense/attack (MVP)
4. **Combat Resolution** - ATK vs DEF calculation (MVP)
5. **Weapon/Defense Purchase** - Buy vũ khí/phòng thủ, validation (MVP)
6. **Scoring & Ranking** - Calculate rankings by vàng→sắt→đá→gỗ (MVP)

### World & Map (2)

7. **Map System** - Isometric grid, spawn locations (MVP)
8. **Spawn & Placement** - Initialize map with 6 resources + 3 castles (MVP)

### Game State (4)

9. **Match State Machine** - LOBBY → COUNTDOWN → PLAYING → RESULTS (MVP)
10. **Team Management** - 3 teams: members, resources, score (MVP)
11. **Timer System** - 30s quiz, 10m match timers (MVP)
12. **Input System** - Handle selection, submission, purchases (MVP)

### Networking & Data (2)

13. **Questions Database** - Load 300+ questions, validation (MVP)
14. **Networking Layer** - WebSocket/RPC, 3-client sync (ALPHA)

### Presentation (2)

15. **UI/HUD System** - Render resources, timer, castle, scores (MVP)
16. **Animation & Feedback** - Movement, placement, effects (MVP basic)

### Features & Safety (2)

17. **Anti-cheat** - Detect quiz peeking, network cheating (ALPHA)
18. **Accessibility** - Colorblind, text scaling, high contrast (POLISH)

---

## Design Order (TIER-Based)

### TIER 1: Foundation (Design First)
1. Questions Database
2. Timer System
3. Map System

### TIER 2: Core (Design Next)
4. Quiz System
5. Resource Management
6. Spawn & Placement
7. Input System

### TIER 3: Gameplay (Design Together)
8. Weapon/Defense Purchase
9. Combat Resolution
10. Chiếm Đóng Lâu Đài
11. Team Management
12. Match State Machine

### TIER 4: Features (After MVP)
13. Scoring & Ranking
14. UI/HUD System
15. Animation & Feedback
16. Networking Layer
17. Anti-cheat
18. Accessibility

### Additional
19. Settings System
20. Audio System

---

## Progress Tracker

| Tier | System | Status | GDD File |
|------|--------|--------|----------|
| 1 | Questions Database | ✅ Approved | design/gdd/questions-database.md |
| 1 | Timer System | ✅ Designed | design/gdd/timer-system.md |
| 1 | Map System | ✅ Designed | design/gdd/map-system.md |
| 2 | Quiz System | ✅ Designed | design/gdd/quiz-system.md |
| 2 | Resource Management | ✅ Approved | design/gdd/resource-management.md |
| 2 | Spawn & Placement | ✅ Approved | design/gdd/spawn-placement.md |
| 2 | Input System | ✅ Approved | design/gdd/input-system.md |
| 3 | Weapon/Defense Purchase | ✅ Approved | design/gdd/weapon-defense.md |
| 3 | Combat Resolution | ✅ Approved | design/gdd/combat-resolution.md |
| 3 | Chiếm Đóng Lâu Đài | ✅ Approved | design/gdd/occupancy-system.md |
| 3 | Team Management | ✅ Approved | design/gdd/team-management.md |
| 3 | Match State Machine | ✅ Approved | design/gdd/match-state-machine.md |
| 4 | Scoring & Ranking | ✅ Approved | design/gdd/scoring-ranking.md |
| 4 | UI/HUD System | ✅ Approved | design/gdd/ui-hud-system.md |
| 4 | Animation & Feedback | ✅ Approved | design/gdd/animation-feedback.md |
| 4 | Networking Layer | ✅ Approved | design/gdd/networking-layer.md |
| 4 | Anti-cheat | ✅ Approved | design/gdd/anti-cheat.md |
| 4 | Accessibility | ✅ Approved | design/gdd/accessibility.md |
| — | Settings System | ✅ Approved | design/gdd/settings-system.md |
| — | Audio System | ✅ Approved | design/gdd/audio-system.md |
| — | Pre-match Setup | ✅ Approved | design/gdd/prematch-setup.md |

---

## MVP Scope (13 Systems)

**Must have for 1 playable 10-minute round:**

✅ Questions Database (30 test Q)  
✅ Timer System  
✅ Map System (1 map)  
✅ Quiz System  
✅ Resource Management  
✅ Spawn & Placement  
✅ Input System (basic)  
✅ Weapon/Defense Purchase  
✅ Combat Resolution  
✅ Chiếm Đóng Lâu Đài  
✅ Team Management (2 teams)  
✅ Match State Machine  
✅ UI/HUD (basic)  

**Can skip:**
❌ Networking (use local test)  
❌ Scoring (simplified)  
❌ Animation (placeholder)  
❌ Anti-cheat  
❌ Accessibility  
❌ Settings (hardcode)  
❌ Audio  

---

## High-Risk Systems

1. **Networking Layer** - 3-client sync critical
2. **Match State Machine** - Orchestrates 5+ systems
3. **Combat Resolution** - Balance-critical
4. **Questions Database** - 300+ quality questions needed
5. **Resource Management** - Economy balance

---

## Next Steps

1. ✅ Systems Index Created
2. ✅ Questions Database GDD Approved (design/gdd/questions-database.md)
3. ✅ Timer System GDD Designed (design/gdd/timer-system.md)
4. ✅ Map System GDD Designed (design/gdd/map-system.md)
5. 🎯 **TIER 1 COMPLETE** — Begin TIER 2 Core Systems Design
6. 🚀 Run `/design-system quiz-system` to start TIER 2 (Quiz System #1)
7. 📋 After TIER 2, continue with TIER 3 Gameplay Systems

---

**Created**: 2026-03-30

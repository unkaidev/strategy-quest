# Godot Engine — Version Reference

| Field | Value |
|-------|-------|
| **Engine Version** | Godot 4.6.1-stable |
| **Release Date** | January 2026 (4.6), March 26, 2026 (4.6.1) |
| **Project Pinned** | 2026-03-30 |
| **Last Docs Verified** | 2026-03-30 |
| **LLM Knowledge Cutoff** | May 2025 |
| **Risk Level** | **HIGH** — Godot 4.6 is beyond LLM training data (~4.3 coverage) |

---

## Knowledge Gap Warning

⚠️ **CRITICAL**: The LLM's training data covers Godot up to approximately **4.3**.
Versions **4.4, 4.5, and 4.6** introduced **significant API changes** and new features
that the model likely does NOT know about or may misrepresent.

**Always cross-reference this directory before suggesting Godot API calls.**

---

## Version Timeline & Risk Assessment

| Version | Release | Training Data? | Key Changes | Risk Level |
|---------|---------|----------------|-------------|-----------|
| **4.3** | ~Mid 2024 | ✅ YES | Core engine maturity | LOW |
| **4.4** | ~Mid 2025 | ⚠️ EDGE | Jolt physics option, FileAccess returns | MEDIUM |
| **4.5** | ~Late 2025 | ❌ NO | Accessibility (AccessKit), variadic args, shader baker, SMAA | HIGH |
| **4.6** | Jan 2026 | ❌ NO | **Jolt default, glow rework, D3D12 default, IK restored** | **HIGH** |

---

## Post-Cutoff Changes Summary (4.4 → 4.6)

### Major Defaults Changed (4.6)
- **Default Rendering Driver (Windows)**: Now **Direct3D 12** (was Vulkan/OpenGL)
- **Default Physics (3D)**: Now **Jolt Physics** (was GodotPhysics3D)
- **Glow Post-Processing**: Now uses **Screen blend mode** (was Soft Light) — much brighter
- **Scene File Format**: `load_steps` no longer written to `.tscn` files

### API Changes (4.5-4.6)
- **Shader Matrices**: `view_matrix` and `inv_view_matrix` now `mat3x4` (not `mat4`) — need transpose
- **Variadic Functions**: New support for `var args` in function definitions
- **Abstract Classes**: New `@abstract` annotation for enforcing implementation
- **IK System**: Restored in 4.6 (was removed in 4.5)

### Android Changes (4.6)
- Project structure reorganized to match Android Studio defaults
- Source files moved: `android/build/src/` → `android/build/src/main/java/`
- Manifest and assets moved into `src/main/` subdirectories

---

## Critical for StrategyQuest

Since we're building a **pixel art 2D isometric game**:

| Feature | Status | Impact |
|---------|--------|--------|
| **Jolt Physics (3D)** | Default but optional | ❌ NOT NEEDED — we use 2D physics |
| **D3D12 on Windows** | Default but not forced | ✅ Good for performance |
| **Glow Rework** | Rendering feature | ⚠️ Affects visual polish, may need tuning |
| **Shader Changes** | Critical if using shaders | ⚠️ Custom shaders need matrix fixes |
| **2D Physics** | Unchanged since 4.3 | ✅ SAFE — no API breaks |

---

## Reference Documentation

- **Official Docs**: https://docs.godotengine.org/en/stable/
- **Migration 4.5→4.6**: https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.6.html
- **Release Notes**: https://godotengine.org/releases/4.6/
- **Changelog**: https://github.com/godotengine/godot/blob/master/CHANGELOG.md

---

## Agent Precautions

All Godot specialist agents should:
1. **Always read** this file before suggesting API calls
2. **Check** `breaking-changes.md` for version-specific issues
3. **Verify** GDScript syntax against 4.6 docs
4. **Watch for**: Shader code, FileAccess usage, physics initialization
5. **Use WebSearch** when uncertain about 4.5+ features

---

## Last Verified

- **Date**: 2026-03-30
- **Godot Version**: 4.6.1-stable (March 26, 2026)

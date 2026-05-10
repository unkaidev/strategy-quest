# Godot 4.4 → 4.6 Breaking Changes

**Last Verified**: 2026-03-30
**Coverage**: All breaking changes from 4.4-stable to 4.6.1-stable

---

## Summary

Godot 4.6 has **relatively few breaking changes** compared to 4.5. Most existing 4.5 projects
will migrate smoothly, with the primary exception being **glow settings** and **GLSL shaders**.

---

## 1. Glow Post-Processing (MAJOR VISUAL IMPACT)

### What Changed
- **Old (4.5)**: Glow used **Soft Light** blend mode, looked subtle
- **New (4.6)**: Glow uses **Screen** blend mode, looks **much brighter**
- Default glow values were lowered to compensate, but you will likely need to adjust

### How It Affects StrategyQuest
🟡 **MODERATE** — If we add glow effects for visual polish (e.g., glowing items, UI),
we'll need to tune the glow strength down from 4.5 projects.

### Action
- When implementing glow: Start with low values (0.1-0.3), test visually
- If migrating from 4.5 prototype: Reduce glow amounts by 30-50%

### Reference
- Official Migration: https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.6.html#glow

---

## 2. GLSL Shader Matrix Changes (CRITICAL FOR CUSTOM SHADERS)

### What Changed
In 4.6, the built-in uniforms `view_matrix` and `inv_view_matrix` changed from `mat4` to `mat3x4`.

```glsl
// OLD (4.5 and earlier)
uniform mat4 CAMERA_MATRIX;
mat4 view = CAMERA_MATRIX;

// NEW (4.6)
uniform mat3x4 CAMERA_MATRIX;  // Now 3x4, not 4x4
// Must transpose if doing matrix math!
```

### How It Affects StrategyQuest
🔴 **CRITICAL IF** we write custom shaders for visual effects (particles, post-processing, tilesets).
🟢 **NOT AFFECTED** if we use only Godot's built-in materials and Visual Shaders.

### Action
- **For custom GLSL shaders in 4.6**:
  ```glsl
  uniform mat3x4 view_matrix;
  void fragment() {
      // If you need a full mat4, reconstruct or transpose appropriately
      // Check Godot 4.6 shader docs for the right approach
  }
  ```
- **Recommendation**: Use **Visual Shaders** instead of raw GLSL (easier, less fragile)

### Reference
- Godot 4.6 Shader Docs: https://docs.godotengine.org/en/stable/tutorials/shaders/

---

## 3. Default Rendering Driver Changes (WINDOWS ONLY)

### What Changed
- **Old**: Windows defaulted to Vulkan or OpenGL
- **New (4.6)**: Windows now defaults to **Direct3D 12**

### How It Affects StrategyQuest
🟢 **BENEFICIAL** — D3D12 is faster on Windows for 2D games. No code changes needed.

### Action
- Existing projects: Can keep Vulkan/OpenGL if preferred, or upgrade to D3D12
- New projects: D3D12 is automatic (good!)
- No shader/code changes needed for basic 2D

---

## 4. Default Physics Engine (3D ONLY)

### What Changed
- **Old (4.5)**: 3D physics defaulted to GodotPhysics3D
- **New (4.6)**: 3D physics defaults to **Jolt Physics**

### How It Affects StrategyQuest
🟢 **NOT AFFECTED** — StrategyQuest uses 2D physics only. This change doesn't touch 2D.

---

## 5. Scene File Format (Minor)

### What Changed
- `load_steps` is no longer written to `.tscn` files
- Files will be slightly smaller
- This is purely cosmetic

### How It Affects StrategyQuest
🟢 **NOT AFFECTED** — Purely internal, no behavior change.

---

## 6. Android Export Structure (IF BUILDING FOR ANDROID)

### What Changed
Android project structure reorganized to match Android Studio defaults:
- Old: `android/build/src/` 
- New: `android/build/src/main/java/` (and manifests/assets in `src/main/`)

### How It Affects StrategyQuest
🟢 **NOT APPLICABLE** — We're targeting PC/Web, not Android yet.

---

## 7. IK System Restored (3D ANIMATION)

### What Changed
- IK (Inverse Kinematics) was removed in 4.5, **restored in 4.6**
- Only relevant for 3D skeletal animation

### How It Affects StrategyQuest
🟢 **NOT AFFECTED** — We're using 2D pixel art, not 3D skeletal animation.

---

## 8. Variadic Function Arguments (NEW FEATURE, NOT BREAKING)

### What's New (4.5+)
GDScript now supports variadic arguments:

```gdscript
# NEW in 4.5+
func sum(var args: Variant) -> int:
    var total = 0
    for arg in args:
        total += arg
    return total

sum(1, 2, 3, 4, 5)  # Works!
```

### How It Affects StrategyQuest
🟢 **BONUS** — Nice to have, not required. Can use in utility functions.

---

## 9. Abstract Class Annotation (NEW FEATURE, NOT BREAKING)

### What's New (4.5+)
New `@abstract` annotation to enforce class implementation:

```gdscript
@abstract
class BaseEntity:
    func take_damage(amount: int):
        push_error("Not implemented!")

# This will warn if you try to instantiate directly
```

### How It Affects StrategyQuest
🟢 **BONUS** — Good for enforcing architecture (e.g., base classes for units).

---

## Checklist for 4.5 → 4.6 Migration

If we ever build a 4.5 prototype and want to migrate to 4.6:

- [ ] Check **glow settings** in any effects (reduce by 30-50%)
- [ ] Check for custom **GLSL shaders** using `view_matrix` (fix mat3x4 issue)
- [ ] Test visual polish on Windows (D3D12 rendering might look different)
- [ ] No changes needed for 2D physics, signals, nodes, or GDScript fundamentals

---

## For Agents: How to Use This File

1. **Before suggesting shader code**: Check section 2
2. **Before suggesting glow effects**: Check section 1
3. **If migrating a 4.5 prototype**: Follow the migration checklist
4. **If building 4.6 from scratch**: Most breaking changes don't apply

---

## Sources

- [Godot 4.5→4.6 Migration Guide](https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.6.html)
- [Godot 4.6 Release Notes](https://godotengine.org/releases/4.6/)
- [Godot GitHub Changelog](https://github.com/godotengine/godot/blob/master/CHANGELOG.md)

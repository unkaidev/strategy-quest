# Godot 4.6 — Current Best Practices

**Last Verified**: 2026-03-30

---

## Overview

This file documents practices recommended for Godot 4.6 that may differ from the
LLM's training data (which covers approximately 4.3).

---

## 1. Static Typing is Standard Practice

Static typing is now the recommended default for all new code.

```
var player_health: int = 100
func take_damage(amount: int) -> void:
    player_health -= amount
```

### For StrategyQuest
- Always type-hint function parameters and return types
- Always type-hint member variables

---

## 2. Use @onready for Node References

The cleanest way to cache node references.

```
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var sprite: Sprite2D = $Sprite2D
```

---

## 3. Use @export for Tunable Values

Make gameplay values editable in the Inspector.

```
@export var max_health: int = 100
@export var move_speed: float = 250.0
```

For StrategyQuest: Export quiz difficulty, resource multipliers, costs.

---

## 4. Use Signals for Decoupling

Signals decouple systems effectively.

```
signal health_changed(new_value: int)
signal unit_died

func take_damage(amount: int) -> void:
    health -= amount
    health_changed.emit(health)
```

---

## 5. Use Enums for Game States

Enums make state machines readable.

```
enum GameState { IDLE, MOVING, ATTACKING, DEAD }
var current_state: GameState = GameState.IDLE
```

For StrategyQuest: LOBBY, PLAYING, RESULTS. Unit states: IDLE, GATHERING, BUILDING, ATTACKING.

---

## 6. Use Async/Await for Animation Chains

Makes animation chains readable.

```
async func play_attack() -> void:
    await animation_player.play("attack")
    await animation_player.animation_finished
```

---

## 7. Resource Files for Data-Driven Design

Store game data in .tres Resource files.

```
class_name QuizQuestion extends Resource
@export var question: String
@export var options: Array[String]
@export var correct_answer: int
```

For StrategyQuest: Questions, balance data, unit stats all in .tres files.

---

## 8. Use PhysicsBody2D Correctly (2D)

For 2D games:
- CharacterBody2D: Moving entities with collisions
- StaticBody2D: Immovable obstacles
- Area2D: Just collision detection (cheaper)

---

## 9. Use Scene Instancing

Scenes are the fundamental building block.

```
var unit = preload("res://units/unit.tscn").instantiate()
add_child(unit)
```

For StrategyQuest: unit.tscn, castle.tscn, quiz_popup.tscn reusable.

---

## 10. Use Autoload Sparingly

Autoload is useful for global state only.

Good: GameManager, QuizManager, NetworkManager
Bad: Individual unit state, UI elements, level data

---

## 11. Performance: Object Pooling

If spawning/destroying many objects, use pooling.

For StrategyQuest: Pool floating damage numbers, particle effects.

---

## Agent Checklist

When reviewing GDScript code:
- All variables are typed
- All function parameters typed with return types
- Signals used for decoupling
- States managed with enums
- Tunable values marked @export
- Node references cached with @onready
- No abuse of Autoload/singletons
- Async/await used for animation chains
- Game data in .tres Resource files
- Appropriate PhysicsBody2D subclass used

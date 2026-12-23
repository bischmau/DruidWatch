---
type: topic
---

# Buff detection and dismissal

A missing-buff warning requires a readable negative aura check. In combat, a spell-name lookup can return nil for an active aura, so the addon additionally checks the helpful aura list before declaring absence. A failed or restricted query, a spell flagged as secret, or an aura with an unreadable name prevents confirmation.

Mark of the Wild and Gift of the Wild share one reminder and dismissal key. The addon still looks for a reapplication while the HUD is suppressed or a form reminder has priority, so a buff return can clear the dismissal. The manual chat check ignores dismissals.

---
type: topic
---

# Warning visibility

Automatic reminders wait four seconds after initial login, two seconds after other world entries, major zone transitions and resting changes, 0.55 seconds after revival, and 0.45 seconds after dismounting. The shared timer keeps the latest deadline when events overlap and rechecks live state on expiry. The capital Cat Form rule adds its own two-second post-combat delay.

Player casts and channels suppress the warning icon and sound through a two-second delay after the cast ends or is interrupted. Starting another cast cancels the previous timer and keeps warnings hidden. Mining uses the same cast events. Matching end events by cast GUID prevents an unrelated cast from restoring warnings. Pending reminders and dismissals continue to update while the warning is hidden. Instant spells have no cast window to suppress.

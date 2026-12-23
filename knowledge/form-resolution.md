---
type: topic
---

# Form resolution

The context check gives arena, battleground, raid, and party instances priority over map and resting state. The six capital map IDs use the Capital city setting and suppress buff reminders. Other rest areas suppress area and buff reminders.

Swimming and capital form reminders apply out of combat and unmounted. A learned Aquatic Form takes priority during swimming, followed by the area's form selection where available. A half-second ticker samples the swim flag only while the Aquatic reminder can apply, and a change triggers a reminder update. Swimming has its own dismissal context.

Leaving a shapeshift form for humanoid form starts a two-second delay for automatic form reminders. Entering a form again cancels the delay. The timer rechecks the current reminder when it expires.

The capital Cat Form reminder pauses indoors and for four seconds after leaving a building or dismounting. A half-second ticker checks indoor transitions and the grace deadline while the capital Cat setting can apply.

During combat, a configured combat form takes precedence over the area selection. No reminder suppresses combat form alerts and is stored as -1. Use area setting retains the value 0. The Bear setting prefers the Dire Bear spell when learned and accepts an active Bear Form as equivalent. When WoW reports an active shapeshift slot but withholds its spell ID, the addon cannot confirm a mismatch and suppresses the form reminder.

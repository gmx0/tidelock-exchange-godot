# Tidelock Exchange

A small original 2D Godot strategy prototype. Every captured platform manufactures its own class of vessel automatically; you're controlling the ready flotillas at each dock, not individual units or territorial sectors.

**Goal:** Secure TIDELOCK and DEEPLOCK together for 7 continuous seconds before the 56-second deadline. Orange rivals use the same factories and transfer rules. Both starting docks lost also ends the run.

- Left-click a blue, owned platform to select its docked group.
- Right-click a linked platform to send the whole current group; Shift + right-click sends half.
- Space starts/pauses the simulation. Orders can be prepared while paused.
- R resets the exact same scenario.
- Skiffs have 1 combat power and shorter travel; barges take 2 power and travel slower. A group containing barges travels at their pace. Opposing dock arrivals trade power; losses are whole vessels, including a partial hit to a barge.
- Production is time-only, stops at the node's local cap, and restarts when dispatch frees space. Reinforcements may exceed the **manufacturing cap**. New production stays where it was made. A neutral or occupied enemy station does not produce until its capture completes.
- Gold rings and bars indicate capture; the regular bar shows factory progress. Dock labels show skiffs (S), barges (B) and total combat power (P).

Open `project.godot` with Godot 4.8 (GL Compatibility) and run the main scene. For a Web export, unzip the export and serve the folder via a local HTTP server, such as `python -m http.server 8000`, then open localhost:8000. Linux x86_64 can run the supplied executable. No network service needed by the game. This is a new prototype, not a copy of a commercial game or a prior prototype. All graphics are original procedural Godot drawing; no third-party game assets. Godot engine notices in GODOT_NOTICES.txt.

Test: `godot --headless --path . --script res://tests/test_exchange.gd`.

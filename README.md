# Hotspot 1v1 Arena - Godot 4

This repository contains a structural, runnable prototype for a local-network 1v1 third-person shooter. It intentionally uses procedural primitives and no protected commercial assets.

## Technology decision

Godot 4 with GDScript is the primary choice:

- Native Android export and touch input.
- Built-in `ENetMultiplayerPeer`, CharacterBody3D, PhysicsRayQuery and mobile-compatible rendering.
- UDP discovery for a hotspot-only one-button join.
- Small binary-friendly gameplay state and multiplayer RPCs.

Unreal Engine would offer stronger fidelity tools but a heavier mobile toolchain and slower iteration. Unity is viable, but Godot is lighter and keeps the complete source accessible.

## Run

1. Install Godot 4.3 or newer.
2. Open `project.godot`.
3. Run the `main.tscn` scene.
4. Use one instance as Host and another as Join.

## Local network

- Host starts ENet on UDP/TCP port `45454`.
- Host broadcasts `HOTSPOT1V1|v1|45454` on UDP port `45455`.
- Join listens on `45455`, connects to the broadcast sender, and requires no internet.
- Multiplayer state is sent at 35 Hz through unreliable ordered RPCs.
- Damage and death are exchanged as reliable RPC events.

Android hotspot isolation can block broadcast packets on some carrier/custom ROM combinations. If discovery fails, ensure the devices are on the Wi-Fi AP network and Wi-Fi client isolation is disabled.

## Android export

1. Install **Android Build Template** and JDK 17.
2. Configure Godot Editor > Editor Settings > Export > Android SDK.
3. Install Android SDK Platform 35 and Build Tools 35.
4. Create or import a debug/release keystore.
5. Use `Project > Export > Android > Export Project`.

Minimum recommended Android API is 24. The export preset targets arm64-v8a.

## Two-phone test

1. Enable the hotspot on phone A and connect phone B.
2. Install the same APK on both phones.
3. In airplane mode, verify both can retain Wi-Fi while cellular is off.
4. Launch both, tap **Create room** on A and **Find room** on B.
5. Tap READY on both.
6. Verify movement prediction, remote interpolation, firing, headshots, armor, gloo wall and medkit on both devices.

## Assets

The prototype is allowed to ship as a blockout only. For production art, use licenses that permit redistribution and commercial use: Kenney (CC0), Quaternius (CC0), Poly Pizza (filter licenses before use), OpenGameArt and Sketchfab models with documented Creative Commons or royalty-free terms. Keep an asset manifest with source URL, author, license and modifications.

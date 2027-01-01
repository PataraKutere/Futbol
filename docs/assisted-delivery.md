# Assisted delivery — target lock
Base: 6a952edd4b3859217681918325a1f323c9daaf11 (main, EDO 1.1.0).

Automatic is the default for absent assist preferences, including shot goal guidance. Explicitly stored Off, Low and Normal modes remain selectable independently; malformed settings still fail closed. No career or signing schema changes.

- Camera-projected input selects a teammate using direction, charge range, predicted meeting position, and interception risk. This applies to normal, driven, through and lofted passes; the same player is retained through the kick windup. Empty or invalid corridors remain space passes.
- Automatic crosses select the recipient in the same directional corridor and refine the launch using actual curved-flight predictions and recipient movement. The locked recipient is revalidated at boot contact. No automatic teammate reassignment or ball steering after release.
- For a stationary locked receiver, the AI approaches the rolling trajectory instead of waiting for the ball at a stale point. Physical reach and swept boot-contact checks still govern possession; opponents can intercept. Neutral user reception assistance includes lofted routes without overriding intentional movement.
- The landing indicator displays the physical meeting point for aerial routes as well as ground deliveries.

The new target_lock.gd test runs at 60 and 120 render sampling. Existing physical direction, contact, and complete-match gates remain intact. Preference tests reflect the newly supported automatic modes but retain invalid-value and persistence checks. Ordinary pushes remain test-only; no APK export is authorized.

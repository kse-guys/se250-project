# Member 2 (Olesia) — architecture decision records

| ADR | Decision | Status |
| --- | --- | --- |
| [001](001_stay_on_log_after_save.md) | After saving, stay on Log and confirm in place; edit opens in a sheet | Accepted |
| [002](002_glossy_mood_jar_visual_direction.md) | Glossy "mood jar" visual direction | Accepted |
| [003](003_two_view_models_and_entry_form_factory.md) | Two view models plus an entry-form factory | Accepted |
| [004](004_single_state_struct_per_view_model.md) | Each view model publishes one `State` struct | Accepted |
| [005](005_jar_driven_by_data_deferred_while_hidden.md) | The jar is driven by data; animations wait until it is visible | Accepted |
| [006](006_uikit_dynamics_jar_and_theme_seam.md) | UIKit Dynamics jar with a theme seam (Strategy) | Accepted |
| [007](007_presentation_effects_behind_protocols.md) | Haptics, Reduce Motion and tilt are behind protocols | Accepted |
| [008](008_weather_permission_when_form_appears.md) | Ask for location permission when the new-entry form appears | Accepted |
| [009](009_scene_delegate_wiring.md) | Wiring the Log tab in `SceneDelegate` | Accepted |
| [010](010_settings_tab_and_table_view.md) | Settings is a 4th tab, built as an inset-grouped table view | Accepted |
| [011](011_reminder_permission_in_context.md) | Daily reminder: permission in context, the system is the source of truth | Accepted |
| [012](012_jar_theme_registry.md) | Jar themes: one registry, picker shown only when there is a choice | Accepted |
| [013](013_presentation_demo_data.md) | Presentation demo data and the in-app loader (data requested from Member 1) | Accepted, amended |
| [014](014_mood_weather_from_insights_and_tab_placeholders.md) | Mood & Weather opens from Insights; placeholders for unbuilt tabs | Accepted |
| [015](015_paging_collection_view_with_blended_background.md) | Paging collection view with blended background | Accepted |
| [016](016_weather_sky_animation_and_glossy_symbols.md) | Weather sky animation (CAEmitterLayer) and glossy SF Symbols | Accepted |

The team-wide ADRs from Member 1 are in [`../../koalla05/adr`](../../koalla05/adr). Designs: [Log screen](../specs/2026-12-13-log-screen-design.md) (ADRs 001–009) [Settings](../specs/2026-12-13-settings-design.md) (ADRs 010–013, handed to Member 4) and [Mood & Weather](../specs/2026-12-13-mood-weather-design.md) (ADRs 014–016).

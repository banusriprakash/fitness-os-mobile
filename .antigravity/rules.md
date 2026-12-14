You are building "Continuous Fitness OS", converting a verified Google Sheets prototype into a production iOS & Android mobile application (Python 3.12 FastAPI + SQLModel backend, Flutter + Riverpod + Drift offline-first mobile app).

NON-NEGOTIABLE ARCHITECTURE RULES:
1. Source of Truth: Follow `specs/01_schema.md` through `specs/06_scripts_and_ui.md` strictly. Never invent arbitrary nutritional values, formulas, or enum values.
2. Token Discipline: NEVER open or read raw files inside `seed_data/`. Write Python/Dart loader scripts that parse `seed_data/*.json` at runtime.
3. Precision & Math: Keep full IEEE-754 / Decimal precision internally during sums and OLS regressions. Round ONLY at final serialization/display using context-aware rules (weight: max 1 decimal stripping .0; weekly trend: max 2 decimals stripping trailing 0s; calories: integer; macros: max 1 decimal stripping .0). Zero floating-point artifacts (e.g., `0.7 kg`, not `0.7000000000000028 kg`).
4. Unit Separation: Body metrics are tracked in KG; gym lifting loads default to LBS (convertible via exact factor 1 lb = 0.45359237 kg). Never assume global food density for volume units (`cup`, `bowl`, `katori`)—resolve strictly from `food_units`.
5. UI Theme: Default to a clean, high-contrast LIGHT theme (`#F8FAFC` background, `#FFFFFF` cards, `#0F172A` text, `#0284C7` primary accent, `#059669` success/optimal, `#D97706` warning). Dark mode may exist as an optional toggle, never the default.
6. Verification Gate: Every prompt must finish by running automated tests (`pytest` or `flutter test`) and passing with 0 failures before stopping.

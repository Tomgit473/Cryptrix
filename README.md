# AR Learning App (Flutter)

A beginner-friendly mobile AR learning app where students explore scientific topics in augmented reality.

## Implemented Features

- Home screen with topic list from Supabase.
- Topic cards with:
  - Title
  - Short description
  - `View AR`, `Edit`, `Delete`
- Add/Edit topic screen (form).
- Model source options:
  - Direct `.glb` URL (recommended)
  - Direct `.gltf` URL (best when self-contained)
  - Upload `.glb`/`.gltf` from local device to Supabase Storage
- Full CRUD with Supabase Postgres.
- Separate AR Scan Setup screen before AR placement for better onboarding.
- AR viewer screen using `ar_flutter_plugin_plus`.
  - Plane-based realtime AR (floor/table detection).
  - Tap on detected plane to place 3D model.
  - Rotate and scale using buttons.
  - Reset size using topic-based recommended scale.
- Wikipedia API integration (mandatory):
  - On topic open, app fetches topic summary and displays it in the info panel.
- Supabase initialization from `--dart-define` (required).

## Data Model

```json
Topic {
  "id": "string",
  "name": "string",
  "description": "string",
  "model_url": "string"
}
```

## Project Structure

- `lib/main.dart` - app bootstrap and Supabase initialization.
- `lib/models/topic.dart` - Topic model.
- `lib/services/supabase_service.dart` - Supabase app initialization.
- `lib/services/supabase_topic_service.dart` - Supabase CRUD for topics.
- `lib/services/wiki_service.dart` - Wikipedia API integration.
- `lib/screens/home_screen.dart` - topic list UI.
- `lib/screens/ar_scan_screen.dart` - AR scan instruction step.
- `lib/screens/topic_form_screen.dart` - add/edit form.
- `lib/screens/ar_viewer_screen.dart` - AR camera view and info panel.
- `lib/widgets/topic_card.dart` - reusable topic card.
- `lib/widgets/info_panel.dart` - Wikipedia text panel.

## Setup

### 1. Install Flutter SDK

Install Flutter and make sure `flutter` is available in terminal PATH.

Also ensure Java 17 is available for Android builds (Gradle/AGP requirement).

### 2. Generate platform folders if missing

If this project does not yet have `android/`, `ios/`, etc. run:

```bash
flutter create .
```

This keeps your `lib/` code and adds native scaffolding.

### 3. Install dependencies

```bash
flutter pub get
```

### 4. Supabase setup (required)

1. Create a Supabase project.
2. Open SQL editor and run:

```sql
create table if not exists public.topics (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null,
  model_url text not null,
  created_at timestamptz not null default now()
);

alter table public.topics enable row level security;

create policy "Allow all for demo"
on public.topics
for all
to anon
using (true)
with check (true);

insert into public.topics (name, description, model_url)
values
('Magnetic Field', 'Explore magnetic lines and force direction.', 'https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Models/master/2.0/2CylinderEngine/glTF-Binary/2CylinderEngine.glb'),
('Electric Field', 'Understand electric force around charged bodies.', 'https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Models/master/2.0/MetalRoughSpheres/glTF-Binary/MetalRoughSpheres.glb'),
('Molecule (H2O)', 'Visualize water molecule geometry in AR.', 'https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Models/master/2.0/WaterBottle/glTF-Binary/WaterBottle.glb'),
('Human Heart', 'Inspect heart structure in an immersive format.', 'https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Models/master/2.0/BrainStem/glTF-Binary/BrainStem.glb')
on conflict do nothing;

insert into storage.buckets (id, name, public)
values ('models', 'models', true)
on conflict (id) do nothing;

create policy "Public read model files"
on storage.objects
for select
to public
using (bucket_id = 'models');

create policy "Anon upload model files"
on storage.objects
for insert
to anon
with check (bucket_id = 'models');
```

3. Copy your project URL and anon key from Supabase settings.
4. Run app with both dart-defines:

```bash
flutter run \
  --dart-define=SUPABASE_URL=YOUR_SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

How to get a GLB model URL:

- Option 1: Direct hosted model URL ending with `.glb` (recommended) or `.gltf`.
- Option 2: Download model locally and use app's `Upload GLB/GLTF from Device` button.
- Sketchfab note: a Sketchfab page URL is not a direct model file. If Sketchfab allows download, download `.glb`/`.gltf` and upload from device.

Example topic document:

```json
{
  "name": "Magnetic Field",
  "description": "Explore magnetic lines and force direction.",
  "model_url": "https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Models/master/2.0/2CylinderEngine/glTF-Binary/2CylinderEngine.glb"
}
```

### 5. Run app

```bash
flutter run
```

## Build APK

```bash
flutter build apk --release
```

Release APK output:

- `build/app/outputs/flutter-apk/app-release.apk`

## Notes for Beginners

- Keep model URLs as direct `.glb` or `.gltf` links.
- `.glb` is the most reliable format for AR placement.
- On first run, use `Seed Examples` in the home screen to add sample topics.
- If Supabase credentials are missing or table setup is incomplete, the app shows a setup error screen.

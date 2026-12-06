# Global Study Platform — Mobile

Flutter application for Android-first, iOS-ready study and learning workflows.
Features are organized by domain; shared infrastructure lives in `lib/core/`.

## Configuration

The app reads only public Supabase configuration at compile time. Supply the
URL and anon/publishable key using `--dart-define`:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://your-project.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=your-public-anon-key
```

`.env.example` is a reference template, not a loaded runtime file. Flutter does
not automatically load dotenv files. Never put a `service_role`, R2 secret, or
AI provider key in this app.

## Development

```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

Drift stores local resource metadata and a durable `sync_operations` outbox.
Every network sync implementation must be idempotent and preserve local edits
when the server reports a newer version.

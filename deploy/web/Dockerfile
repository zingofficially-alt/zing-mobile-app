# Builds the Flutter web app and serves it with Caddy. Build from the repo root:
#   docker build -f deploy/web/Dockerfile --build-arg SUPABASE_URL=... .
# buildpack-deps already has git, curl, unzip and xz, which Flutter needs.
FROM buildpack-deps:bookworm AS build

# Same version as .github/workflows/android-test-build.yml
ARG FLUTTER_VERSION=3.47.9
RUN git clone --depth 1 -b "$FLUTTER_VERSION" https://github.com/flutter/flutter /opt/flutter
ENV PATH="/opt/flutter/bin:$PATH" CI=true
RUN flutter precache --web --no-android --no-ios --no-linux --no-macos --no-windows

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY lib lib
COPY assets assets
COPY web web

# Railway passes the service variables with these names as build arguments.
# They end up in the public JavaScript, so never add a secret here.
ARG SUPABASE_URL
ARG SUPABASE_PUBLISHABLE_KEY
ARG API_BASE_URL
ARG GOOGLE_MAPS_API_KEY
RUN test -n "$SUPABASE_URL" && test -n "$SUPABASE_PUBLISHABLE_KEY" \
  || { echo "Set SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY on this service."; exit 1; }
RUN case "$SUPABASE_PUBLISHABLE_KEY" in sb_secret_*) \
  echo "SUPABASE_PUBLISHABLE_KEY holds a secret key. Use the publishable one."; exit 1;; esac
RUN flutter build web --release --no-web-resources-cdn --no-wasm-dry-run \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
  --dart-define=API_BASE_URL="$API_BASE_URL" \
  --dart-define=GOOGLE_MAPS_API_KEY="$GOOGLE_MAPS_API_KEY"

FROM caddy:2-alpine
COPY deploy/web/Caddyfile /etc/caddy/Caddyfile
COPY --from=build /app/build/web /srv

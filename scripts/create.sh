#!/usr/bin/env sh

set -eu

REPO="hideuch/monorepo-template"
REF="main"
PROJECT_NAME=""
SCOPE=""
INIT_GIT=1

usage() {
  cat <<'EOF'
Usage:
  curl -fsSL https://raw.githubusercontent.com/hideuch/monorepo-template/main/scripts/create.sh | sh -s -- [project-name] [options]

Options:
  --scope <name>   Workspace package scope to replace @acme (default: @<project-name>)
  --ref <ref>      Git branch or tag to download (default: main)
  --no-git         Skip git init
  -h, --help       Show this help message

Examples:
  curl -fsSL https://raw.githubusercontent.com/hideuch/monorepo-template/main/scripts/create.sh | sh -s -- my-app
  curl -fsSL https://raw.githubusercontent.com/hideuch/monorepo-template/main/scripts/create.sh | sh -s -- my-app --scope @my-org
EOF
}

die() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

read_tty() {
  prompt="$1"
  default_val="$2"
  if [ ! -r /dev/tty ]; then
    printf '%s' "$default_val"
    return
  fi
  if [ -n "$default_val" ]; then
    printf '%s [%s]: ' "$prompt" "$default_val" >/dev/tty
  else
    printf '%s: ' "$prompt" >/dev/tty
  fi
  IFS= read -r answer </dev/tty || answer=""
  if [ -z "$answer" ]; then
    printf '%s' "$default_val"
  else
    printf '%s' "$answer"
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    --scope)
      [ $# -ge 2 ] || die "--scope requires a value"
      SCOPE="$2"
      shift 2
      ;;
    --scope=*)
      SCOPE="${1#*=}"
      shift
      ;;
    --ref)
      [ $# -ge 2 ] || die "--ref requires a value"
      REF="$2"
      shift 2
      ;;
    --ref=*)
      REF="${1#*=}"
      shift
      ;;
    --no-git)
      INIT_GIT=0
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      die "Unknown option: $1"
      ;;
    *)
      if [ -z "$PROJECT_NAME" ]; then
        PROJECT_NAME="$1"
      else
        die "Unexpected argument: $1"
      fi
      shift
      ;;
  esac
done

INTERACTIVE=0
if [ -z "$PROJECT_NAME" ]; then
  if [ ! -r /dev/tty ]; then
    usage >&2
    die "Project name is required in non-interactive mode"
  fi
  INTERACTIVE=1
  PROJECT_NAME="$(read_tty "Project name" "my-app")"
fi

[ -n "$PROJECT_NAME" ] || die "Project name cannot be empty"

# Extract base directory name for default scope / SST app name
BASE_NAME="$(basename "$PROJECT_NAME")"
DEFAULT_SLUG="$(printf '%s' "$BASE_NAME" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9-]/-/g; s/^-*//; s/-*$//')"
[ -n "$DEFAULT_SLUG" ] || DEFAULT_SLUG="app"

if [ -z "$SCOPE" ]; then
  if [ "$INTERACTIVE" -eq 1 ]; then
    SCOPE="$(read_tty "Workspace scope (replaces @acme)" "@${DEFAULT_SLUG}")"
  else
    SCOPE="@${DEFAULT_SLUG}"
  fi
fi

# Ensure scope starts with @
case "$SCOPE" in
  @*) ;;
  *) SCOPE="@${SCOPE}" ;;
esac

# Validate scope format (@lowercase-alnum-hyphen)
case "$SCOPE" in
  @[a-z0-9]*)
    if printf '%s' "${SCOPE#@}" | grep -q '[^a-z0-9._-]'; then
      die "Invalid scope name: $SCOPE"
    fi
    ;;
  *)
    die "Invalid scope name: $SCOPE"
    ;;
esac

if [ -e "$PROJECT_NAME" ]; then
  die "Target path already exists: $PROJECT_NAME"
fi

command -v curl >/dev/null 2>&1 || die "curl is required"
command -v tar >/dev/null 2>&1 || die "tar is required"

TARBALL_URL="https://codeload.github.com/${REPO}/tar.gz/${REF}"

printf 'Downloading %s (%s) into %s...\n' "$REPO" "$REF" "$PROJECT_NAME"
mkdir -p "$PROJECT_NAME"
if ! curl -fsSL "$TARBALL_URL" | tar -xz --strip-components=1 -C "$PROJECT_NAME"; then
  rm -rf "$PROJECT_NAME"
  die "Failed to download or extract template from $TARBALL_URL"
fi

# Remove template bootstrap script from the generated project
rm -f "${PROJECT_NAME}/scripts/create.sh"

# Portable in-place string replacement (works on both macOS BSD sed and GNU sed)
replace_in_file() {
  file="$1"
  from="$2"
  to="$3"
  tmp="${file}.tmp.$$"
  sed "s|${from}|${to}|g" "$file" > "$tmp"
  if [ -x "$file" ]; then
    chmod +x "$tmp"
  fi
  mv "$tmp" "$file"
}

# Replace @acme scope across project files
if [ "$SCOPE" != "@acme" ]; then
  printf 'Replacing @acme -> %s...\n' "$SCOPE"
  find "$PROJECT_NAME" -type f \
    ! -path '*/.git/*' \
    ! -path '*/node_modules/*' \
    ! -name '*.png' \
    ! -name '*.ico' \
    ! -name '*.jpg' \
    ! -name '*.jpeg' \
    ! -name '*.webp' \
    ! -name '*.woff*' | while IFS= read -r file; do
    if grep -q '@acme/' "$file" 2>/dev/null; then
      replace_in_file "$file" '@acme/' "${SCOPE}/"
    fi
  done
fi

# Update SST app name in infra/sst.config.ts
SST_CONFIG="${PROJECT_NAME}/infra/sst.config.ts"
if [ -f "$SST_CONFIG" ] && grep -q 'name: "notion-light"' "$SST_CONFIG" 2>/dev/null; then
  replace_in_file "$SST_CONFIG" 'name: "notion-light"' "name: \"${DEFAULT_SLUG}\""
fi

if [ "$INIT_GIT" -eq 1 ]; then
  if command -v git >/dev/null 2>&1; then
    printf 'Initializing git repository...\n'
    (cd "$PROJECT_NAME" && git init -q)
  else
    printf 'Warning: git not found, skipping git init\n' >&2
  fi
fi

cat <<EOF

Done! Created ${PROJECT_NAME} (scope: ${SCOPE}).

Next steps:
  cd ${PROJECT_NAME}
  mise install
  pnpm install
  pnpm --filter ${SCOPE}/ui exec playwright install chromium
  pnpm dev
EOF

# The WoW: Forever client. Override with WOW_FOREVER_DIR.
client := env("WOW_FOREVER_DIR", home_directory() / "Games/Battle.net/World of Warcraft/_forever_")
addon := "FixGamePadCursor"

# List recipes.
default:
    @just --list

# The gate for "done": TOC/XML file references, luacheck, stylua --check, LuaLS.
check: toc lint fmt-check types

# Symlink the addon folder into the client; edits then need only /reload.
link:
    #!/usr/bin/env bash
    set -euo pipefail
    dest="{{ client }}/Interface/AddOns/{{ addon }}"
    if [ -L "$dest" ]; then echo "already linked: $dest -> $(readlink "$dest")"; exit 0; fi
    if [ -e "$dest" ]; then echo "$dest exists and is not a symlink; move it aside first" >&2; exit 1; fi
    ln -s "{{ justfile_directory() }}/{{ addon }}" "$dest"
    echo "linked $dest"

# Remove the client symlink (never a real folder).
unlink:
    #!/usr/bin/env bash
    set -euo pipefail
    dest="{{ client }}/Interface/AddOns/{{ addon }}"
    if [ -L "$dest" ]; then rm "$dest"; echo "unlinked $dest"; else echo "not a symlink: $dest" >&2; exit 1; fi

# Every file the TOC or an XML include names must exist: a missing one fails silently in-game.
toc:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}/{{ addon }}"
    missing=0
    check() { # $1 = path as written, $2 = directory it is relative to
      local f="$2/${1//\\//}"
      if [ ! -f "$f" ]; then echo "missing: ${f#./} (named in $3)"; missing=1; fi
    }
    while IFS= read -r line; do
      line=${line%$'\r'}; line=${line#$'\xef\xbb\xbf'}
      case "$line" in ''|'#'*) continue ;; esac
      line=${line%% \[*}                     # drop [AllowLoadGameType ...] suffixes
      case "$line" in *'['*) continue ;; esac # [Family]/[Game] path variables
      check "$line" . "{{ addon }}.toc"
    done < "{{ addon }}.toc"
    while IFS= read -r xml; do
      while IFS= read -r ref; do check "$ref" "$(dirname "$xml")" "${xml#./}"; done \
        < <(grep -oP '<(Script|Include)\s+file="\K[^"]+' "$xml" || true)
    done < <(find . -name '*.xml' -not -path './Libs/*')
    [ "$missing" = 0 ] && echo "toc: all references present"
    exit "$missing"

# Lint with luacheck (config: .luacheckrc).
lint:
    luacheck -q .

# Check globals against the Forever UI source and API annotations (needs `just refs`).
types:
    #!/usr/bin/env bash
    set -uo pipefail
    cd "{{ justfile_directory() }}"
    if [ ! -d .ref/wow-ui-source ]; then echo "types: run 'just refs' first" >&2; exit 1; fi
    lua-language-server --check . --checklevel=Warning --logpath=.devenv/luals 2>&1 \
      | sed 's/\x1b\[[0-9;]*m//g' | tr '\r' '\n' | grep -a -e '\[Warning\]' -e '\[Error\]' -e '^Diagnosis'
    exit "${PIPESTATUS[0]}"

# Format the addon with stylua.
fmt:
    stylua {{ addon }}

# Fail if anything needs formatting.
fmt-check:
    stylua --check {{ addon }}

# Tail the client's FrameXML.log, where "Error loading" for a bad TOC/XML lands.
log lines="40":
    tail -n {{ lines }} "{{ client }}/Logs/FrameXML.log"

# Print this addon's SavedVariables as the client last wrote them (on /reload or logout).
sv:
    #!/usr/bin/env bash
    shopt -s nullglob
    found=0
    for f in "{{ client }}"/WTF/Account/*/SavedVariables/{{ addon }}.lua \
             "{{ client }}"/WTF/Account/*/*/*/SavedVariables/{{ addon }}.lua; do
      echo "== ${f#"{{ client }}/"}"; cat "$f"; echo; found=1
    done
    [ "$found" = 1 ] || echo "no SavedVariables yet: /reload in-game first"

# Fetch reference sources into ~/.cache/wow-addon-refs and link them at .ref/.
refs:
    #!/usr/bin/env bash
    set -euo pipefail
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/wow-addon-refs"
    mkdir -p "$cache"
    fetch() { # dir url branch [sparse paths...]
      local name=$1 dir="$cache/$1" url=$2 branch=$3; shift 3
      if [ -d "$dir/.git" ]; then
        git -C "$dir" fetch -q --depth 1 origin "$branch"
        git -C "$dir" reset -q --hard FETCH_HEAD
      elif [ $# -gt 0 ]; then
        git clone -q --depth 1 --filter=blob:none --sparse -b "$branch" "$url" "$dir"
        git -C "$dir" sparse-checkout set "$@"
      else
        git clone -q --depth 1 -b "$branch" "$url" "$dir"
      fi
      echo "$name: $(git -C "$dir" log -1 --format='%h %cs %s')"
    }
    # Blizzard's UI for the Forever client (game type camelot). Updates daily.
    fetch wow-ui-source https://github.com/Gethe/wow-ui-source.git forever
    # LuaLS annotations for the mainline API (.luarc.json loads them).
    fetch wow-api https://github.com/Ketho/vscode-wow-api.git master Annotations/Core
    ln -sfn "$cache" "{{ justfile_directory() }}/.ref"

# Zip the addon folder into dist/, named from the TOC version.
dist:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}"
    version=$(sed -n 's/^## Version: *//p' {{ addon }}/{{ addon }}.toc | tr -d '\r')
    mkdir -p dist
    out="dist/{{ addon }}-$version.zip"
    rm -f "$out"
    zip -qr "$out" {{ addon }} -x '*/.*'
    echo "$out"

# Upload the dist zip for the TOC version to CurseForge; needs CURSEFORGE_API_TOKEN in .env (gitignored).
curseforge: dist
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}"
    set -a; . ./.env; set +a
    : "${CURSEFORGE_API_TOKEN:?set CURSEFORGE_API_TOKEN in .env}"
    toc={{ addon }}/{{ addon }}.toc
    field() { sed -n "s/^## $1: *//p" "$toc" | tr -d '\r'; }
    version=$(field Version) interface=$(field Interface) project=$(field X-Curse-Project-ID)
    # The game version comes from the TOC's Interface number, the changelog from this version's section.
    api=https://wow.curseforge.com/api
    # The token goes to curl through a file descriptor, so it never shows in the process list or the terminal.
    cf() { curl -sS --fail-with-body -H @<(printf 'X-Api-Token: %s' "$CURSEFORGE_API_TOKEN") "$@"; }
    metadata=$(cf "$api/game/versions" | python3 -c '
    import json, re, sys
    version, interface = sys.argv[1:3]
    ids = [v["id"] for v in json.load(sys.stdin) if v.get("apiVersion") == interface]
    if not ids: sys.exit(f"CurseForge has no game version for Interface {interface}")
    notes = re.search(rf"^## {re.escape(version)}\n(.*?)(?=^## |\Z)", open("CHANGELOG.md").read(), re.S | re.M)
    if not notes: sys.exit(f"CHANGELOG.md has no section for {version}")
    print(json.dumps({"displayName": f"{{ addon }} {version}", "releaseType": "release", "gameVersions": ids,
                      "changelogType": "markdown", "changelog": notes.group(1).strip()}))
    ' "$version" "$interface")
    echo "$metadata"
    cf --form-string "metadata=$metadata" -F "file=@dist/{{ addon }}-$version.zip" "$api/projects/$project/upload-file"
    echo

set unstable

package-name := 'server-diagram'
tmpdir := env('XDG_RUNTIME_DIR', '/tmp') / package-name
# Local Typst package directory (macOS / Linux)
local-packages := if os() == "macos" { env('HOME') / "Library/Application Support/typst/packages" } else { env('XDG_DATA_HOME', env('HOME') / ".local/share") / "typst/packages" }
_package-version := `sed -n 's/^version = "\(.*\)"/\1/p' typst.toml`

default:
    just --list

# –––––– [ Test ] ––––––

# Compile every file in tests/ (assertions fail the build)
[script]
test:
    mkdir -p {{tmpdir}}
    status=0
    for f in tests/*.typ; do
        echo "compiling $f"
        typst compile --root . "$f" "{{tmpdir}}/$(basename "$f" .typ).pdf" || status=1
    done
    exit $status

check-style staging-only="false":
    typos
    files=$(if [ "{{staging-only}}" = true ]; then git diff --cached --name-only --diff-filter=d -- '*.typ'; else git ls-files '*.typ'; fi); [ -z "$files" ] || typstyle --check $files

format:
    typstyle -i $(git ls-files '*.typ')

# Build the PNGs in examples/ (imports the AWS icons into aws-icons/ first if they are missing)
example:
    typst compile --root . --ppi 144 examples/on-prem.typ "examples/on-prem-{p}.png" && rm -f examples/on-prem-3.png
    test -f aws-icons/index.typ || just import-aws aws-icons
    typst compile --root . --ppi 144 examples/aws.typ examples/aws.png

# –––––– [ Icons ] ––––––

# Save Azure (and Microsoft 365) architecture icons as SVGs in `dest`, for use with `icon: azure.icon(..)`.
# Microsoft allows them only in diagrams, training and documentation: keep them out of the published package.
import-azure dest="azure-icons" m365="false":
    python3 -I scripts/import-drawio-library.py "{{dest}}" --skip "000 all azure public service icons" \
        github:dwarfered/azure-architecture-icons-for-drawio/azure-public-service-icons \
        {{ if m365 == "true" { "github:dwarfered/azure-architecture-icons-for-drawio/2024-microsoft-365-content-icons" } else { "" } }}

aws-icons-url := "https://d1.awsstatic.com/onedam/marketing-channels/website/public/shared/architecture-icon-release/Icon-package_07312026.5846e92413caa21490223536cc97f1269e44fa92.zip"

# `package` is the zip from https://aws.amazon.com/architecture/icons/ (file or URL; default: the 2026-07-31 release).
# AWS allows them in diagrams and documents: keep them out of the published package.
# Save the AWS Architecture Icons (services, resources, groups, categories) as SVGs in `dest`
import-aws dest="aws-icons" package=aws-icons-url:
    python3 -I scripts/import-drawio-library.py "{{dest}}" "aws:{{package}}"

# List the icon sets on icons.diagrams.net, optionally filtered (e.g. `just icon-sets cisco`)
icon-sets filter="":
    python3 -I scripts/import-drawio-library.py --list "{{filter}}"

# Import icon sets from icons.diagrams.net into `dest` (e.g. `just get-icons icons kubernetes servers`, or `all`)
get-icons dest +sets:
    python3 -I scripts/import-drawio-library.py "{{dest}}" {{ prepend("diagrams-net:", sets) }}

# Save the icons of any draw.io library (file, URL or github:<owner>/<repo>/<path>) as images in `dest`
import-icons dest +sources:
    python3 -I scripts/import-drawio-library.py "{{dest}}" {{sources}}

# –––––– [ Release ] ––––––
_version-regex := '[0-9]+\.[0-9]+\.[0-9]+'

# Bump the version, tag it and copy the package into a clone of typst/packages
release new-version packages-repo-root: && (cp-to-packages new-version packages-repo-root)
    @echo Testing if index and staging area are empty
    test -z "$(git status --porcelain)"
    sed -Ei '' 's|@preview/{{package-name}}:{{_version-regex}}|@preview/{{package-name}}:{{new-version}}|g' README.md
    sed -Ei '' 's|^version = "{{_version-regex}}"|version = "{{new-version}}"|' typst.toml
    sed -i '' "s/CURRENT/{{new-version}}/" CHANGELOG.md
    git add README.md typst.toml CHANGELOG.md
    git commit -m "Bump version to {{new-version}}."
    git tag -a {{new-version}} -m "Release {{new-version}}"
    @echo Don\'t forget to push the commit and tag, and to open a pull request for the new version!

# Copy the publishable files (README, LICENSE, typst.toml, src/) into the packages repository
[script]
cp-to-packages new-version packages-repo-root:
    folder="{{packages-repo-root / "packages/preview" / package-name / new-version}}"
    rm -rf "$folder"
    mkdir -p "$folder"
    git ls-files -co --exclude-standard -- README.md LICENSE typst.toml src | tar -cf - -T - | tar -xf - -C "$folder"

# Install the working tree as @preview/{{package-name}}:<current version> for local testing
[script]
install-local:
    folder="{{local-packages / "preview" / package-name / _package-version}}"
    rm -rf "$folder"
    mkdir -p "$folder"
    git ls-files -co --exclude-standard -- README.md LICENSE typst.toml src | tar -cf - -T - | tar -xf - -C "$folder"
    echo "installed to $folder"

# –––––– [ Setup ] ––––––

setup: setup-pre-commit-hooks

[confirm("Add pre-commit hook to .git/hooks/pre-commit?")]
setup-pre-commit-hooks:
    echo "just pre-commit" >> .git/hooks/pre-commit
    chmod +x .git/hooks/pre-commit

pre-commit: (check-style "true") test

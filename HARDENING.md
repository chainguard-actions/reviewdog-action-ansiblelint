<!-- markdownlint-disable -->

# Hardening Report: reviewdog--action-ansiblelint/v1.21.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **reviewdog--action-ansiblelint/v1.21.0** was hardened automatically. 3 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### unsafe-shell (severity: high)

script.sh, the supporting script that action.yml runs, downloads the reviewdog install script with curl and pipes it straight into sh: `curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/<sha>/install.sh | sh -s -- -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}"`. The URL is pinned to a commit, but piping remote content into a shell is still the flagged pattern. Download it to a file first, optionally check its hash, then run it as a separate step.

Locations:

- `script.sh:9`

### script-injection (severity: high)

Rule (b): script.sh expands workflow-controlled inputs without quotes. INPUT_ANSIBLELINT_FLAGS comes from inputs.ansiblelint_flags and INPUT_REVIEWDOG_FLAGS comes from inputs.reviewdog_flags. Offending lines: `ansible-lint -p ${INPUT_ANSIBLELINT_FLAGS} \` and `      ${INPUT_REVIEWDOG_FLAGS}`. These are not array assignments with a shellcheck SC2086/SC2206 directive, so the exemption does not apply. Recommended fix, which keeps the whitespace-separated list behaviour: put each value into an array on its own line, e.g. `# shellcheck disable=SC2206` followed by `LINT_FLAGS=(${INPUT_ANSIBLELINT_FLAGS})`, and do the same for the reviewdog flags. Then pass them as "${LINT_FLAGS[@]}" and "${RD_FLAGS[@]}".

Locations:

- `script.sh:19`
- `script.sh:27`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed script.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/script.sh b/script.sh
index 90f92ae..010c950 100755
--- a/script.sh
+++ b/script.sh
@@ -6,7 +6,13 @@ TEMP_PATH="$(mktemp -d)"
 PATH="${TEMP_PATH}:$PATH"
 
 echo '::group::🐶 Installing reviewdog ... https://github.com/reviewdog/reviewdog'
-curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
+REVIEWDOG_INSTALLER="$(mktemp)"
+if ! curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh -o "${REVIEWDOG_INSTALLER}" || [ ! -s "${REVIEWDOG_INSTALLER}" ]; then
+  echo "Failed to download reviewdog installer" >&2
+  exit 1
+fi
+sh "${REVIEWDOG_INSTALLER}" -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
+rm -f "${REVIEWDOG_INSTALLER}"
 echo '::endgroup::'
 
 echo '::group:: Installing ansible-lint ... https://github.com/ansible/ansible-lint'

```

Locations:

- `script.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** unsafe-shell, script-injection, prior-fix

**Notes:**

script.sh: the reviewdog installer (still pinned to the same commit) is now downloaded to a temp file, checked that it isn't empty, then run with `sh "$file" -b "$TEMP_PATH" "$REVIEWDOG_VERSION"`. The pipe-only `-s --` was dropped, so the installer sees the same arguments as before. This puts back the previous harden's change. ansiblelint_flags and reviewdog_flags are now loaded into bash arrays by unquoted assignment, each with a shellcheck SC2206 directive. The arrays split on whitespace and expand globs exactly like the old unquoted use, and are passed as "${LINT_FLAGS[@]}" and "${RD_FLAGS[@]}". reviewdog still reads ansible-lint's output through the pipe, with no xargs. The script is #!/bin/bash and runs as a composite step, so arrays work. No tests were run.


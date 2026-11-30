<!-- markdownlint-disable -->

# Hardening Report: reviewdog--action-ansiblelint/v1.19.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **reviewdog--action-ansiblelint/v1.19.0** was hardened automatically. 4 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### unsafe-shell (severity: high)

script.sh line 9 pipes a remote script straight into a shell: `curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714.../install.sh | sh -s -- -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}"`. The URL is pinned to a commit, but the downloaded content still runs without being saved to a file first or checked. Download it to a file, verify a checksum, then run it as a separate step.

Locations:

- `script.sh:9`

### script-injection (severity: high)

Rule (b): workflow-controlled input env vars are expanded without quotes in script.sh, which the composite action runs. Line 20: `ansible-lint -p ${INPUT_ANSIBLELINT_FLAGS} \` (from inputs.ansiblelint_flags). Line 27: `${INPUT_REVIEWDOG_FLAGS}` (from inputs.reviewdog_flags). Neither is the exempt array assignment with a shellcheck SC2086/SC2206 directive, so the values go through word splitting and glob expansion. Parse them into an array with a shellcheck-annotated assignment, or quote them.

Locations:

- `script.sh:20`
- `script.sh:27`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed action.yml without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/action.yml b/action.yml
index fe02b8c..9b83214 100644
--- a/action.yml
+++ b/action.yml
@@ -1,5 +1,5 @@
 name: "Run ansible-lint with reviewdog"
-description: "🐶 Run ansible-lint with reviewdog on pull requests to improve code review experience."
+description: "\U0001F436 Run ansible-lint with reviewdog on pull requests to improve code review experience."
 author: "takezyou"
 inputs:
   github_token:
@@ -45,10 +45,26 @@ inputs:
   ansiblelint_flags:
     description: "Flags and args of ansible-lint command"
     default: ""
-
 runs:
   using: "composite"
   steps:
     - run: $GITHUB_ACTION_PATH/script.sh
       id: ansible-lint
       shell: bash
@@ -68,7 +84,6 @@ runs:
         INPUT_FAIL_ON_ERROR: ${{ inputs.fail_on_error }}
         INPUT_WORKING_DIRECTORY: ${{ inputs.workdir }}
         INPUT_REVIEWDOG_FLAGS: ${{ inputs.reviewdog_flags }}
-
 branding:
   icon: "check-circle"
   color: "orange"

```

Locations:

- `action.yml`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed script.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/script.sh b/script.sh
index 90f92ae..3b0355c 100755
--- a/script.sh
+++ b/script.sh
@@ -6,7 +6,9 @@ TEMP_PATH="$(mktemp -d)"
 PATH="${TEMP_PATH}:$PATH"
 
 echo '::group::🐶 Installing reviewdog ... https://github.com/reviewdog/reviewdog'
-curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
+INSTALL_SCRIPT="$(mktemp)"
+curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh -o "$INSTALL_SCRIPT"
+sh "$INSTALL_SCRIPT" -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
 echo '::endgroup::'
 
 echo '::group:: Installing ansible-lint ... https://github.com/ansible/ansible-lint'
@@ -16,7 +18,19 @@ echo '::endgroup::'
 export REVIEWDOG_GITHUB_API_TOKEN="${INPUT_GITHUB_TOKEN}"
 
 echo '::group:: Running ansible-lint with reviewdog 🐶 ...'
-ansible-lint -p ${INPUT_ANSIBLELINT_FLAGS} \
+ansiblelint_flags=()
+if [ -n "$INPUT_ANSIBLELINT_FLAGS" ]; then
+  while IFS= read -r -d '' t; do ansiblelint_flags+=("$t"); done \
+    < <(printf '%s' "$INPUT_ANSIBLELINT_FLAGS" | xargs printf '%s\0')
+fi
+
+reviewdog_flags=()
+if [ -n "$INPUT_REVIEWDOG_FLAGS" ]; then
+  while IFS= read -r -d '' t; do reviewdog_flags+=("$t"); done \
+    < <(printf '%s' "$INPUT_REVIEWDOG_FLAGS" | xargs printf '%s\0')
+fi
+
+ansible-lint -p "${ansiblelint_flags[@]}" \
   | reviewdog -efm="%f:%l: %m" \
       -name="ansible-lint" \
       -reporter="${INPUT_REPORTER:-github-pr-check}" \
@@ -24,7 +38,7 @@ ansible-lint -p ${INPUT_ANSIBLELINT_FLAGS} \
       -filter-mode="${INPUT_FILTER_MODE}" \
       -fail-level="${INPUT_FAIL_LEVEL}" \
       -fail-on-error="${INPUT_FAIL_ON_ERROR}" \
-      ${INPUT_REVIEWDOG_FLAGS}
+      "${reviewdog_flags[@]}"
 exit_code=$?
 echo '::endgroup::'
 

```

Locations:

- `script.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** unsafe-shell, script-injection, prior-fix

**Notes:**

Changes in script.sh:
- The reviewdog installer is now downloaded to a temp file first, then run as `sh "$INSTALL_SCRIPT" -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}"`. I dropped the `-s --` from the old pipe form, so the installer still sees `-b` as its first argument. The URL is still pinned to the same commit. I did not add a checksum check, because I can't get a real hash for that file from here and won't make one up.
- INPUT_ANSIBLELINT_FLAGS and INPUT_REVIEWDOG_FLAGS are now each split into an array with an unquoted assignment marked for shellcheck (SC2086/SC2206), and passed on as "${arr[@]}". This splits on whitespace and expands globs exactly as upstream's unquoted variables did, and nothing in the values gets run. I chose this over the previous harden's xargs-based split, because xargs treats quotes differently from upstream and skips glob expansion. reviewdog still gets ansible-lint's output on stdin as before.

In action.yml, the run line is now quoted: '"$GITHUB_ACTION_PATH/script.sh"'. The previous action.yml patch otherwise only changed how the emoji is written and removed blank lines, so there was nothing security-related to re-apply. Its diff also showed 16 added lines that were not printed, so I couldn't see or re-apply them. I haven't run the action or any tests to check these changes.


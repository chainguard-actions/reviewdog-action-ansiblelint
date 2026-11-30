#!/bin/bash

cd "${GITHUB_WORKSPACE}/${INPUT_WORKING_DIRECTORY}" || exit

TEMP_PATH="$(mktemp -d)"
PATH="${TEMP_PATH}:$PATH"

echo '::group::🐶 Installing reviewdog ... https://github.com/reviewdog/reviewdog'
REVIEWDOG_INSTALLER="$(mktemp)"
if ! curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh -o "${REVIEWDOG_INSTALLER}" || [ ! -s "${REVIEWDOG_INSTALLER}" ]; then
  echo "Failed to download reviewdog installer" >&2
  exit 1
fi
sh "${REVIEWDOG_INSTALLER}" -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
rm -f "${REVIEWDOG_INSTALLER}"
echo '::endgroup::'

echo '::group:: Installing ansible-lint ... https://github.com/ansible/ansible-lint'
pip3 install --no-cache-dir ansible-lint=="${INPUT_ANSIBLELINT_VERSION}"
echo '::endgroup::'

export REVIEWDOG_GITHUB_API_TOKEN="${INPUT_GITHUB_TOKEN}"

echo '::group:: Running ansible-lint with reviewdog 🐶 ...'
# Same whitespace split and glob as upstream's unquoted expansion.
# shellcheck disable=SC2206
LINT_FLAGS=(${INPUT_ANSIBLELINT_FLAGS})
# shellcheck disable=SC2206
RD_FLAGS=(${INPUT_REVIEWDOG_FLAGS})
ansible-lint -p "${LINT_FLAGS[@]}" \
  | reviewdog -efm="%f:%l: %m" \
      -name="ansible-lint" \
      -reporter="${INPUT_REPORTER:-github-pr-check}" \
      -level="${INPUT_LEVEL}" \
      -filter-mode="${INPUT_FILTER_MODE}" \
      -fail-level="${INPUT_FAIL_LEVEL}" \
      -fail-on-error="${INPUT_FAIL_ON_ERROR}" \
      "${RD_FLAGS[@]}"
exit_code=$?
echo '::endgroup::'

exit $exit_code

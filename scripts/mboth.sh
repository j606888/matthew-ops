# Run a git command against both matthew-api and matthew-next at once.
#
# Usage:
#   mboth status -sb
#   mboth branch --show-current
#   mboth fetch
#
# Source this from your shell rc, e.g.:
#   source /Users/dingding/projects/matthew/scripts/mboth.sh
mboth() {
  local root="/Users/dingding/projects/matthew"
  local d
  for d in matthew-api matthew-next; do
    echo "── $d ──"
    git -C "$root/$d" --no-pager "$@"
  done
}

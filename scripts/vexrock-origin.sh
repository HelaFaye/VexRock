#!/usr/bin/env bash
# Validate the canonical VexRock GitHub origin after the repository rename.
vexrock_is_canonical_origin() {
  case "${1:-}" in
    https://github.com/HelaFaye/VexRock|https://github.com/HelaFaye/VexRock.git|git@github.com:HelaFaye/VexRock|git@github.com:HelaFaye/VexRock.git|ssh://git@github.com/HelaFaye/VexRock|ssh://git@github.com/HelaFaye/VexRock.git)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

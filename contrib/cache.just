# Manages in-repo untracked cache

cache := ".cache"

[unix]
_cache:
    @mkdir -p {{ cache }}

[windows]
_cache:
    @New-Item -ItemType Directory -Force {{ cache }} | Out-Null

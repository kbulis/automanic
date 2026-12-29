# The common application's infrastructure, after every other application's.
(cd common && docker compose run --rm deploy destroy /infrastructure "$1")

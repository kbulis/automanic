# Every application's infrastructure, in any order.
(cd $application && docker compose run --rm deploy destroy /infrastructure "$1")

# The common application's infrastructure, after every other application's.

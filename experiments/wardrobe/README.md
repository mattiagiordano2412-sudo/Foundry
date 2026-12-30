# Wardrobe selection guard — synthetic proof only

A separate fail-closed adapter contract for a future guest-authoritative wardrobe. No actual game/menu hook is enabled. No offsets, assets, fabricated costume IDs or unlock writes are included. A genuine original menu adapter must supply a fresh verified snapshot of available/unlocked rows and the actual equipped outfit, revalidate on the guest thread, dispatch only the original selection action, and confirm the equipped result separately from save persistence.

Run:

    cc -std=c11 -Wall -Wextra -Werror -pedantic test_wardrobe_contract.c -o /tmp/usm-wardrobe-qa
    /tmp/usm-wardrobe-qa

The tests use only synthetic row IDs: stale input, locked/unknown availability, profile/menu changes, one-shot consent, dispatch versus actual applied state and timeout. No game execution or working wardrobe claim.

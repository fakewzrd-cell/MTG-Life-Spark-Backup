# One View offline XP claims

One View still works with no network, account, or server. Cross-phone XP uses a local pairing model:

1. Each install generates an Ed25519 keypair and stores the private seed in Hive on that device. Private keys are not in source and are not shipped.
2. The table phone shows a pairing QR (`lifespark-pair:`) with its host id and public key.
3. A friend scans that pairing QR on their phone before claiming XP.
4. After a finished table, the host signs a version 2 `lifespark-xp:` claim with the host private key. The claim is bound to the recipient `pid`.
5. The friend verifies the signature with the paired public key, checks recipient binding, and records the claim key so a replay cannot award XP twice.

## What this does not guarantee

- A valid signature proves the claim was issued by the paired table phone and was not altered. It does **not** prove that a real match was played.
- Anyone who can operate the table phone can issue claims.
- Pairing is local and offline. There is no cloud revocation list.
- Photographing a signed claim QR still lets the intended recipient redeem it. Tampering with the payload fails verification.

## Legacy unsigned claims

Older unsigned `lifespark-xp:` JSON is rejected. The app does not silently trust those payloads. The friend should pair and ask the table phone to show a new signed claim.

## Product limits

This pass does not deploy servers, change account permissions, or add cloud verification. Stronger proof that a match occurred would need a product decision and infrastructure the user has not approved.

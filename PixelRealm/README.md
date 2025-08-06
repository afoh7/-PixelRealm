 **PixelRealm**, a blockchain-based gaming subscription system:

---

# 🎮 PixelRealm Protocol

**PixelRealm** is a blockchain-based smart contract system built in Clarity for managing gaming subscriptions on a block-height basis. It enables game developers to offer tiered access to players through secure and transparent smart contract logic on the Stacks blockchain.

## 📌 Overview

PixelRealm allows players to subscribe to gaming experiences using STX tokens. Subscriptions are tracked via block height, supporting multiple tiers, auto-renew options, and detailed player profiles. It’s optimized for transparency, fair access, and efficient payments.

## 📚 Table of Contents

* [Features](#features)
* [Architecture](#architecture)
* [Smart Contract Details](#smart-contract-details)
* [Subscription Flow](#subscription-flow)
* [Public Interfaces](#public-interfaces)
* [Admin Interfaces](#admin-interfaces)
* [Error Codes](#error-codes)
* [Security Considerations](#security-considerations)
* [Development](#development)
* [License](#license)

---

## 🚀 Features

* 🧾 **Gaming Subscription Management** via on-chain block duration
* 💰 **Tier-Based Pricing** for different subscription levels
* 🔁 **Auto-Renewal Control** for recurring gameplay
* 🔐 **Access Control** via game master (admin)
* 📦 **Immutable Player Profiles** & audit trail
* 💸 **STX Payments** securely transferred to the game master
* 📈 **Dynamic Tier Updates** by the admin

---

## 🏗️ Architecture

```
┌────────────────────┐        ┌────────────────────┐
│  Player Profiles   │◄──────►│ Subscription Ledger│
└────────────────────┘        └────────────────────┘
           ▲                             ▲
           │                             │
           ▼                             ▼
     ┌────────────┐             ┌─────────────────┐
     │ tx-sender  │             │  Gaming Tiers   │
     └────────────┘             └─────────────────┘
                  ▲
                  │
            ┌─────────────┐
            │ Game Master │
            └─────────────┘
```

---

## 📜 Smart Contract Details

* **Language**: Clarity (Stacks blockchain)
* **Main Contract**: `PixelRealm`
* **Key Concepts**:

  * **Subscriptions are time-bound** via `block-height`
  * **Payments in STX** transferred securely on-chain
  * **Profiles are updated only through smart contract logic**
  * **Auto-renewal flags** control recurring access

---

## 🔁 Subscription Flow

1. 🧍 Player calls `join-realm` to subscribe.
2. 🧾 The contract:

   * Validates tier and play duration.
   * Calculates cost.
   * Creates `player-profile` and `subscription-ledger` entries.
   * Transfers STX to game master.
3. 🛠️ Player can later:

   * Extend playtime via `extend-playtime`.
   * Toggle auto-renew via `toggle-auto-renew`.
   * Quit the realm using `quit-realm`.

---

## 🧑‍💻 Public Interfaces

### `join-realm(tier-id, play-blocks, auto-renew)`

Start a subscription. Validates tier and transfers payment.

* Returns: `ok (uint)` (player-id) or `err` code.

---

### `extend-playtime(additional-blocks)`

Extends subscription time. Charges player based on tier.

* Returns: `ok (uint)` (new end block) or `err`.

---

### `quit-realm()`

Immediately ends subscription and disables auto-renew.

* Returns: `ok true` or `err`.

---

### `toggle-auto-renew()`

Toggles the player’s auto-renewal setting.

* Returns: `ok (bool)` (new value) or `err`.

---

### `get-player-profile(player)`

View a player's profile.

* Returns: player struct or `none`.

---

### `get-subscription-by-id(player-id)`

Look up a subscription record.

* Returns: subscription struct or `none`.

---

### `get-gaming-tier(tier-id)`

Retrieve information about a specific tier.

* Returns: tier struct or `none`.

---

### `calculate-subscription-cost(tier-id, play-blocks)`

Calculates the cost based on duration and tier.

* Returns: `ok (uint)` or `err`.

---

### `get-play-blocks-remaining(player)`

Returns remaining blocks of subscription.

* Returns: `some uint` or `none`.

---

## 🛠️ Admin Interfaces

### `create-gaming-tier(name, cost, min-duration, max-duration)`

Adds a new tier.

* Only callable by game master.
* Returns: `ok tier-id`.

---

### `update-gaming-tier(tier-id, name, cost, min, max, active)`

Modifies an existing tier’s values.

* Only callable by game master.
* Returns: `ok true`.

---

### `transfer-realm-control(new-master)`

Assigns a new game master.

* Returns: `ok true`.

---

## ⚠️ Error Codes

| Error Code | Description                |
| ---------- | -------------------------- |
| `u200`     | Access Denied              |
| `u201`     | Invalid Play Duration      |
| `u202`     | Insufficient Funds         |
| `u203`     | Active Subscription Exists |
| `u204`     | No Existing Subscription   |
| `u205`     | Subscription Expired       |
| `u206`     | Invalid Tier               |

---

## 🔐 Security Considerations

* **Ownership restricted to game master** (admin) for tier creation, modification, and control transfer.
* **STX transfers are wrapped in `try!`** to ensure safe fund handling.
* **All profile and ledger entries are immutable except via contract logic**.
* **Auto-renew toggle and quit options** give players full control over recurring charges.

---
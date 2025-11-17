;; Bitcoin-Powered WiFi Mesh Network Smart Contract
;; Robust Clarity Implementation with Built-in Functions

;; Constants for network configuration
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERROR-OWNER-ONLY (err u100))
(define-constant ERROR-NOT-FOUND (err u101))
(define-constant ERROR-ALREADY-REGISTERED (err u102))
(define-constant ERROR-INSUFFICIENT-STAKE (err u103))
(define-constant MIN-STAKE u1000000)
(define-constant REWARD-PER-BLOCK u100)
(define-constant MAX-NODES u1000)

;; Data structures for mesh nodes
(define-map nodes
  { node-id: principal }
  {
    owner: principal,
    ip-hash: (buff 32),
    stake: uint,
    uptime: uint,
    packets-routed: uint,
    registered-at: uint,
    last-heartbeat: uint,
    active: bool
  }
)

(define-map node-rewards
  { node-id: principal }
  { total-earned: uint, last-claimed: uint }
)

(define-map network-stats
  { network-id: uint }
  {
    total-nodes: uint,
    total-packets: uint,
    total-stake-locked: uint,
    created-at: uint
  }
)

(define-data-var network-counter uint u0)
(define-data-var node-counter uint u0)

;; Core function to register a mesh node
(define-public (register-node (ip-hash (buff 32)) (stake uint))
  (let
    ((node-id tx-sender)
     (exists (map-get? nodes { node-id: node-id })))
    ;; Validate ip-hash is not empty (32 bytes required)
    (asserts! (is-eq (len ip-hash) u32) (err u105))
    ;; Validate stake parameter is within reasonable bounds
    (asserts! (<= stake u1000000000000) (err u106))
    (asserts! (is-none exists) ERROR-ALREADY-REGISTERED)
    (asserts! (>= stake MIN-STAKE) ERROR-INSUFFICIENT-STAKE)
    (try! (stx-transfer? stake tx-sender (as-contract tx-sender)))
    (map-set nodes
      { node-id: node-id }
      {
        owner: tx-sender,
        ip-hash: ip-hash,
        stake: stake,
        uptime: u0,
        packets-routed: u0,
        registered-at: block-height,
        last-heartbeat: block-height,
        active: true
      }
    )
    (map-set node-rewards
      { node-id: node-id }
      { total-earned: u0, last-claimed: block-height }
    )
    (var-set node-counter (+ (var-get node-counter) u1))
    (ok true)
  )
)

;; Function to update node heartbeat and track activity
(define-public (send-heartbeat (packets-count uint))
  (let
    ((node-id tx-sender)
     (node-data (map-get? nodes { node-id: node-id })))
    (match node-data
      node
      (let
        ((new-uptime (+ (get uptime node) u1))
         (new-packets (+ (get packets-routed node) packets-count)))
        (map-set nodes
          { node-id: node-id }
          (merge node
            {
              uptime: new-uptime,
              packets-routed: new-packets,
              last-heartbeat: block-height,
              active: true
            }
          )
        )
        (ok new-uptime)
      )
      ERROR-NOT-FOUND
    )
  )
)

;; Function to claim accumulated rewards
(define-public (claim-rewards)
  (let
    ((node-id tx-sender)
     (node-data (map-get? nodes { node-id: node-id }))
     (rewards-data (map-get? node-rewards { node-id: node-id })))
    (match node-data
      node
      (match rewards-data
        rewards
        (let
          ((blocks-since-claim (- block-height (get last-claimed rewards)))
           (uptime-bonus (/ (get uptime node) u100))
           (packets-bonus (/ (get packets-routed node) u1000))
           (active-bonus (if (get active node) u100 u0))
           (reward-amount (+ (* blocks-since-claim REWARD-PER-BLOCK) (+ uptime-bonus (+ packets-bonus active-bonus)))))
          (asserts! (> reward-amount u0) ERROR-INSUFFICIENT-STAKE)
          ;; Fixed: stx-transfer? returns (response bool uint), use try! to unwrap
          (try! (as-contract (stx-transfer? reward-amount tx-sender (get owner node))))
          (map-set node-rewards
            { node-id: node-id }
            {
              total-earned: (+ (get total-earned rewards) reward-amount),
              last-claimed: block-height
            }
          )
          (ok reward-amount)
        )
        ERROR-NOT-FOUND
      )
      ERROR-NOT-FOUND
    )
  )
)

;; Admin function to deactivate inactive nodes
(define-public (deactivate-node (node-id principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERROR-OWNER-ONLY)
    ;; Validate node-id is not zero address
    (asserts! (not (is-eq node-id 'SP000000000000000000002Q6VF78)) (err u107))
    (let ((node-data (map-get? nodes { node-id: node-id })))
      (match node-data
        node
        (let
          ((time-since-heartbeat (- block-height (get last-heartbeat node))))
          (if (> time-since-heartbeat u14400)
            (begin
              (map-set nodes
                { node-id: node-id }
                (merge node { active: false })
              )
              (ok true)
            )
            (err u104)
          )
        )
        ERROR-NOT-FOUND
      )
    )
  )
)

;; Function to unstake and deregister node
(define-public (unregister-node)
  (let
    ((node-id tx-sender)
     (node-data (map-get? nodes { node-id: node-id })))
    (match node-data
      node
      (begin
        (try! (as-contract (stx-transfer? (get stake node) tx-sender (get owner node))))
        (map-delete nodes { node-id: node-id })
        (var-set node-counter (- (var-get node-counter) u1))
        (ok (get stake node))
      )
      ERROR-NOT-FOUND
    )
  )
)

;; Read-only function to get node status
(define-read-only (get-node-info (node-id principal))
  (ok (map-get? nodes { node-id: node-id }))
)

;; Read-only function to get node rewards
(define-read-only (get-node-rewards (node-id principal))
  (ok (map-get? node-rewards { node-id: node-id }))
)

;; Read-only function to get network statistics
(define-read-only (get-network-stats)
  (ok {
    total-nodes: (var-get node-counter),
    network-id: (var-get network-counter)
  })
)

;; Read-only function to check node active status
(define-read-only (is-node-active (node-id principal))
  (match (map-get? nodes { node-id: node-id })
    node (ok (get active node))
    (err u999)
  )
)

;; Owner function to initialize network
(define-public (initialize-network)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERROR-OWNER-ONLY)
    (var-set network-counter (+ (var-get network-counter) u1))
    (ok (var-get network-counter))
  )
)

;; Enhanced reward calculation with performance multiplier
(define-read-only (calculate-node-rewards (node-id principal))
  (match (map-get? nodes { node-id: node-id })
    node
    (match (map-get? node-rewards { node-id: node-id })
      rewards
      (let
        ((blocks-since-claim (- block-height (get last-claimed rewards)))
         (uptime-ratio (/ (get uptime node) u100))
         (packets-ratio (/ (get packets-routed node) u1000))
         (base-reward (* blocks-since-claim REWARD-PER-BLOCK))
         (active-bonus (if (get active node) u100 u0))
         (total-reward (+ base-reward (+ uptime-ratio (+ packets-ratio active-bonus)))))
        (ok total-reward)
      )
      (err u101)
    )
    (err u101)
  )
)

;; Function to calculate node performance score
(define-read-only (get-node-performance (node-id principal))
  (match (map-get? nodes { node-id: node-id })
    node
    (let
      ((uptime-score (/ (get uptime node) u100))
       (packets-score (/ (get packets-routed node) u10000))
       (active-bonus (if (get active node) u100 u0)))
      (ok (+ (+ uptime-score packets-score) active-bonus))
    )
    (err u101)
  )
)

;; Batch reward distribution for multiple nodes (admin)
(define-public (distribute-batch-rewards (node-ids (list 50 principal)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERROR-OWNER-ONLY)
    (ok (fold process-reward-distribution node-ids u0))
  )
)

;; Helper function for batch reward processing
(define-private (process-reward-distribution (node-id principal) (count uint))
  (match (map-get? nodes { node-id: node-id })
    node
    (if (get active node)
      (+ count u1)
      count
    )
    count
  )
)

;; Added new enhanced batch distribution function that safely transfers rewards
(define-public (distribute-rewards-safe (node-id principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERROR-OWNER-ONLY)
    ;; Validate node-id is not zero address
    (asserts! (not (is-eq node-id 'SP000000000000000000002Q6VF78)) (err u107))
    (let
      ((node-data (map-get? nodes { node-id: node-id }))
       (rewards-data (map-get? node-rewards { node-id: node-id })))
      (match node-data
        node
        (match rewards-data
          rewards
          (let
            ((blocks-since-claim (- block-height (get last-claimed rewards)))
             (uptime-bonus (/ (get uptime node) u100))
             (packets-bonus (/ (get packets-routed node) u1000))
             (active-bonus (if (get active node) u100 u0))
             (reward-amount (+ (* blocks-since-claim REWARD-PER-BLOCK) (+ uptime-bonus (+ packets-bonus active-bonus)))))
            (asserts! (> reward-amount u0) ERROR-INSUFFICIENT-STAKE)
            (try! (as-contract (stx-transfer? reward-amount tx-sender (get owner node))))
            (map-set node-rewards
              { node-id: node-id }
              {
                total-earned: (+ (get total-earned rewards) reward-amount),
                last-claimed: block-height
              }
            )
            (ok reward-amount)
          )
          ERROR-NOT-FOUND
        )
        ERROR-NOT-FOUND
      )
    )
  )
)

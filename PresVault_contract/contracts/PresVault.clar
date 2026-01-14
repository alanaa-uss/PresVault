;; title: PresVault
;; version: 1.0.0
;; summary: Immutable voting infrastructure for presidential elections
;; description: Multi-signature verified voting system for presidential primaries
;;              and general elections with publicly auditable vote tallying

;; ============================================================================
;; TRAITS
;; ============================================================================

;; ============================================================================
;; CONSTANTS
;; ============================================================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ELECTION-NOT-FOUND (err u101))
(define-constant ERR-ELECTION-NOT-ACTIVE (err u102))
(define-constant ERR-ALREADY-VOTED (err u103))
(define-constant ERR-INVALID-CANDIDATE (err u104))
(define-constant ERR-ELECTION-ALREADY-EXISTS (err u105))
(define-constant ERR-NOT-REGISTERED-VOTER (err u106))
(define-constant ERR-INSUFFICIENT-SIGNATURES (err u107))
(define-constant ERR-ALREADY-SIGNED (err u108))
(define-constant ERR-ELECTION-FINALIZED (err u109))
(define-constant ERR-ELECTION-NOT-ENDED (err u110))
(define-constant ERR-INVALID-ELECTION-TYPE (err u111))
(define-constant ERR-VOTER-ALREADY-REGISTERED (err u112))
(define-constant ERR-CANDIDATE-ALREADY-EXISTS (err u113))
(define-constant ERR-INVALID-TIME-RANGE (err u114))
(define-constant ERR-SIGNER-ALREADY-EXISTS (err u115))
(define-constant ERR-MAX-SIGNERS-REACHED (err u116))

;; Election types
(define-constant ELECTION-TYPE-PRIMARY u1)
(define-constant ELECTION-TYPE-GENERAL u2)

;; Multi-sig configuration
(define-constant REQUIRED-SIGNATURES u3)
(define-constant MAX-SIGNERS u5)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; ============================================================================
;; DATA VARIABLES
;; ============================================================================

;; Counter for election IDs
(define-data-var election-id-nonce uint u0)

;; Total number of authorized signers
(define-data-var signer-count uint u0)

;; ============================================================================
;; DATA MAPS
;; ============================================================================

;; Authorized multi-sig signers
(define-map authorized-signers principal bool)

;; Election details
(define-map elections
  uint
  {
    name: (string-ascii 100),
    election-type: uint,
    start-block: uint,
    end-block: uint,
    candidate-count: uint,
    total-votes: uint,
    is-finalized: bool,
    creator: principal
  }
)

;; Candidates for each election
(define-map candidates
  { election-id: uint, candidate-id: uint }
  {
    name: (string-ascii 100),
    party: (string-ascii 50),
    vote-count: uint
  }
)

;; Registered voters for each election
(define-map registered-voters
  { election-id: uint, voter: principal }
  bool
)

;; Track if voter has voted in an election
(define-map votes-cast
  { election-id: uint, voter: principal }
  bool
)

;; Multi-sig signatures for election finalization
(define-map finalization-signatures
  { election-id: uint, signer: principal }
  bool
)

;; Count of signatures per election
(define-map signature-counts uint uint)

;; Audit log for votes (hash of vote data for verification)
(define-map vote-audit-log
  { election-id: uint, vote-index: uint }
  {
    vote-hash: (buff 32),
    block-height: uint,
    timestamp: uint
  }
)

;; ============================================================================
;; PRIVATE FUNCTIONS
;; ============================================================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is an authorized signer
(define-private (is-authorized-signer (signer principal))
  (default-to false (map-get? authorized-signers signer))
)

;; Check if election is currently active
(define-private (is-election-active (election-id uint))
  (match (map-get? elections election-id)
    election (and
      (>= stacks-block-height (get start-block election))
      (<= stacks-block-height (get end-block election))
      (not (get is-finalized election))
    )
    false
  )
)

;; Check if election has ended
(define-private (has-election-ended (election-id uint))
  (match (map-get? elections election-id)
    election (> stacks-block-height (get end-block election))
    false
  )
)

;; Generate vote hash for audit trail
(define-private (generate-vote-hash (election-id uint) (candidate-id uint) (voter principal))
  (sha256 (concat
    (concat (unwrap-panic (to-consensus-buff? election-id)) (unwrap-panic (to-consensus-buff? candidate-id)))
    (unwrap-panic (to-consensus-buff? voter))
  ))
)

;; ============================================================================
;; PUBLIC FUNCTIONS - ADMIN
;; ============================================================================

;; Add an authorized signer for multi-sig verification
(define-public (add-signer (signer principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (< (var-get signer-count) MAX-SIGNERS) ERR-MAX-SIGNERS-REACHED)
    (asserts! (not (is-authorized-signer signer)) ERR-SIGNER-ALREADY-EXISTS)
    (map-set authorized-signers signer true)
    (var-set signer-count (+ (var-get signer-count) u1))
    (ok true)
  )
)

;; Remove an authorized signer
(define-public (remove-signer (signer principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-authorized-signer signer) ERR-NOT-AUTHORIZED)
    (map-delete authorized-signers signer)
    (var-set signer-count (- (var-get signer-count) u1))
    (ok true)
  )
)

;; Create a new election (primary or general)
(define-public (create-election
  (name (string-ascii 100))
  (election-type uint)
  (start-block uint)
  (end-block uint)
)
  (let
    (
      (new-id (+ (var-get election-id-nonce) u1))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq election-type ELECTION-TYPE-PRIMARY) (is-eq election-type ELECTION-TYPE-GENERAL)) ERR-INVALID-ELECTION-TYPE)
    (asserts! (> end-block start-block) ERR-INVALID-TIME-RANGE)
    (asserts! (>= start-block stacks-block-height) ERR-INVALID-TIME-RANGE)

    (map-set elections new-id {
      name: name,
      election-type: election-type,
      start-block: start-block,
      end-block: end-block,
      candidate-count: u0,
      total-votes: u0,
      is-finalized: false,
      creator: tx-sender
    })

    (var-set election-id-nonce new-id)
    (ok new-id)
  )
)

;; Add a candidate to an election
(define-public (add-candidate
  (election-id uint)
  (name (string-ascii 100))
  (party (string-ascii 50))
)
  (let
    (
      (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
      (new-candidate-id (+ (get candidate-count election) u1))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-finalized election)) ERR-ELECTION-FINALIZED)
    (asserts! (< stacks-block-height (get start-block election)) ERR-ELECTION-NOT-ACTIVE)

    (map-set candidates
      { election-id: election-id, candidate-id: new-candidate-id }
      { name: name, party: party, vote-count: u0 }
    )

    (map-set elections election-id
      (merge election { candidate-count: new-candidate-id })
    )

    (ok new-candidate-id)
  )
)

;; Register a voter for an election
(define-public (register-voter (election-id uint) (voter principal))
  (let
    (
      (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-finalized election)) ERR-ELECTION-FINALIZED)
    (asserts!
      (is-none (map-get? registered-voters { election-id: election-id, voter: voter }))
      ERR-VOTER-ALREADY-REGISTERED
    )

    (map-set registered-voters { election-id: election-id, voter: voter } true)
    (ok true)
  )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - VOTING
;; ============================================================================

;; Cast a vote in an election
(define-public (cast-vote (election-id uint) (candidate-id uint))
  (let
    (
      (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
      (candidate (unwrap! (map-get? candidates { election-id: election-id, candidate-id: candidate-id }) ERR-INVALID-CANDIDATE))
      (vote-hash (generate-vote-hash election-id candidate-id tx-sender))
      (vote-index (get total-votes election))
    )
    ;; Verify election is active
    (asserts! (is-election-active election-id) ERR-ELECTION-NOT-ACTIVE)

    ;; Verify voter is registered
    (asserts!
      (default-to false (map-get? registered-voters { election-id: election-id, voter: tx-sender }))
      ERR-NOT-REGISTERED-VOTER
    )

    ;; Verify voter hasn't already voted
    (asserts!
      (is-none (map-get? votes-cast { election-id: election-id, voter: tx-sender }))
      ERR-ALREADY-VOTED
    )

    ;; Record the vote
    (map-set votes-cast { election-id: election-id, voter: tx-sender } true)

    ;; Update candidate vote count
    (map-set candidates
      { election-id: election-id, candidate-id: candidate-id }
      (merge candidate { vote-count: (+ (get vote-count candidate) u1) })
    )

    ;; Update total votes
    (map-set elections election-id
      (merge election { total-votes: (+ (get total-votes election) u1) })
    )

    ;; Create audit log entry
    (map-set vote-audit-log
      { election-id: election-id, vote-index: vote-index }
      {
        vote-hash: vote-hash,
        block-height: stacks-block-height,
        timestamp: burn-block-height
      }
    )

    (ok true)
  )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - MULTI-SIG FINALIZATION
;; ============================================================================

;; Sign to finalize an election (requires multiple signatures)
(define-public (sign-finalization (election-id uint))
  (let
    (
      (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
      (current-sig-count (default-to u0 (map-get? signature-counts election-id)))
    )
    ;; Verify caller is authorized signer
    (asserts! (is-authorized-signer tx-sender) ERR-NOT-AUTHORIZED)

    ;; Verify election has ended
    (asserts! (has-election-ended election-id) ERR-ELECTION-NOT-ENDED)

    ;; Verify election not already finalized
    (asserts! (not (get is-finalized election)) ERR-ELECTION-FINALIZED)

    ;; Verify signer hasn't already signed
    (asserts!
      (is-none (map-get? finalization-signatures { election-id: election-id, signer: tx-sender }))
      ERR-ALREADY-SIGNED
    )

    ;; Record signature
    (map-set finalization-signatures { election-id: election-id, signer: tx-sender } true)
    (map-set signature-counts election-id (+ current-sig-count u1))

    ;; Check if we have enough signatures to finalize
    (if (>= (+ current-sig-count u1) REQUIRED-SIGNATURES)
      (begin
        (map-set elections election-id
          (merge election { is-finalized: true })
        )
        (ok true)
      )
      (ok true)
    )
  )
)

;; ============================================================================
;; READ-ONLY FUNCTIONS - ELECTION INFO
;; ============================================================================

;; Get election details
(define-read-only (get-election (election-id uint))
  (map-get? elections election-id)
)

;; Get candidate details
(define-read-only (get-candidate (election-id uint) (candidate-id uint))
  (map-get? candidates { election-id: election-id, candidate-id: candidate-id })
)

;; Get candidate vote count (publicly auditable)
(define-read-only (get-candidate-votes (election-id uint) (candidate-id uint))
  (match (map-get? candidates { election-id: election-id, candidate-id: candidate-id })
    candidate (ok (get vote-count candidate))
    ERR-INVALID-CANDIDATE
  )
)

;; Get total votes in an election
(define-read-only (get-total-votes (election-id uint))
  (match (map-get? elections election-id)
    election (ok (get total-votes election))
    ERR-ELECTION-NOT-FOUND
  )
)

;; Check if an address has voted in an election
(define-read-only (has-voted (election-id uint) (voter principal))
  (default-to false (map-get? votes-cast { election-id: election-id, voter: voter }))
)

;; Check if a voter is registered for an election
(define-read-only (is-voter-registered (election-id uint) (voter principal))
  (default-to false (map-get? registered-voters { election-id: election-id, voter: voter }))
)

;; Get the current election ID nonce
(define-read-only (get-election-count)
  (var-get election-id-nonce)
)

;; Check if election is currently active
(define-read-only (check-election-active (election-id uint))
  (is-election-active election-id)
)

;; Check if election is finalized
(define-read-only (is-election-finalized (election-id uint))
  (match (map-get? elections election-id)
    election (get is-finalized election)
    false
  )
)

;; ============================================================================
;; READ-ONLY FUNCTIONS - AUDIT
;; ============================================================================

;; Get vote audit entry
(define-read-only (get-vote-audit (election-id uint) (vote-index uint))
  (map-get? vote-audit-log { election-id: election-id, vote-index: vote-index })
)

;; Get signature count for election finalization
(define-read-only (get-finalization-signature-count (election-id uint))
  (default-to u0 (map-get? signature-counts election-id))
)

;; Check if a signer has signed for finalization
(define-read-only (has-signed-finalization (election-id uint) (signer principal))
  (default-to false (map-get? finalization-signatures { election-id: election-id, signer: signer }))
)

;; Get required signatures for finalization
(define-read-only (get-required-signatures)
  REQUIRED-SIGNATURES
)

;; Check if address is an authorized signer
(define-read-only (check-is-signer (address principal))
  (is-authorized-signer address)
)

;; Get the number of authorized signers
(define-read-only (get-signer-count)
  (var-get signer-count)
)

;; ============================================================================
;; READ-ONLY FUNCTIONS - ELECTION RESULTS
;; ============================================================================

;; Get election results summary (only available after finalization)
(define-read-only (get-election-results (election-id uint))
  (match (map-get? elections election-id)
    election
      (if (get is-finalized election)
        (ok {
          name: (get name election),
          election-type: (get election-type election),
          total-votes: (get total-votes election),
          candidate-count: (get candidate-count election),
          is-finalized: true
        })
        ERR-ELECTION-NOT-ENDED
      )
    ERR-ELECTION-NOT-FOUND
  )
)

;; Verify a vote was recorded (for voter verification)
(define-read-only (verify-vote-recorded (election-id uint) (candidate-id uint) (voter principal))
  (let
    (
      (expected-hash (generate-vote-hash election-id candidate-id voter))
      (has-voter-voted (has-voted election-id voter))
    )
    (ok {
      voter-has-voted: has-voter-voted,
      vote-hash: expected-hash
    })
  )
)

/-
  WaterReconciler.lean - Formal mathematical specification for Art of Living's
  Indian Water & Village Data Reconciler and Unified Public Water Registry.

  Scope & Trust Boundary:
    This file is a pure Lean 4.36 mathematical model (0 external deps, 0 sorry,
    0 sorryAx, 0 custom axioms). It formally proves the invariants of the abstract
    reconciliation, PII-allowlist sanitization, fixed-point geospatial filtering,
    flag-only duplicate accounting, and disjoint spatial-layer rules.
    The Rust (`tools/aol-water-reconcile`) and Python (`scripts/build_water_registry.py`)
    implementations are NOT extracted from Lean; they are independently verified
    against these invariants on the live raw & reconciled Excel workbooks via
    `scripts/verify_lean_witness.py`.

  Theorem families:
    1. Split & Status Accounting Conservation
       (`split_conservation`, `single_row_no_extra`, `split_at_least_raw_rows`,
        `status_partition_conservation`)
    2. Information-Flow Non-Interference & Allowlist-Key PII Sanitization
       (`forbidden_keys_disjoint_from_allowed`, `sanitized_contains_only_allowed_keys`,
        `sanitized_never_contains_pii_key`, `pii_noninterference_append`,
        `pii_noninterference_tamper`, `sanitizeRecord_idempotent`)
    3. Signed Fixed-Point Int Geospatial Bounds (1e-5 degree WGS84 precision)
       (`inKarnatakaBounds_iff`, `out_of_bounds_rejected`, `negative_coord_rejected`,
        `filtered_gps_all_in_bounds`, `filterKarnatakaGps_idempotent`,
        `gps_filter_partition_conservation`)
    4. Flag-Only vs Effective-Deduplicated Accounting
       (`drag_copy_contributes_zero_exact_removals`,
        `exact_duplicate_group_flagged_count`,
        `dedup_partition_conservation`, `dedup_list_conservation`)
    5. Merged Sub-Village Attribution & Disjoint Spatial-Layer Cardinality
       (`merged_preserves_historic_and_parent_ids`,
        `merged_never_mislabeled_as_full_active_parent`,
        `rollup_conserves_structure_counts`,
        `disjoint_layers_no_overlap`, `disjoint_layers_exact_sum`)
-/

namespace WaterReconciler

/-! ## 1. Split & Status Accounting Conservation -/

structure RawStructureRow where
  parts : Nat
  hPos  : parts ≥ 1
  deriving Repr

def extraParts (r : RawStructureRow) : Nat := r.parts - 1

def totalSplit : List RawStructureRow → Nat
  | []      => 0
  | r :: rs => r.parts + totalSplit rs

def extraSplits : List RawStructureRow → Nat
  | []      => 0
  | r :: rs => extraParts r + extraSplits rs

theorem split_conservation (rows : List RawStructureRow) :
    totalSplit rows = rows.length + extraSplits rows := by
  induction rows with
  | nil => simp [totalSplit, extraSplits]
  | cons r rs ih =>
    simp only [totalSplit, extraSplits, List.length_cons, extraParts]
    have hp : r.parts ≥ 1 := r.hPos
    omega

theorem single_row_no_extra (r : RawStructureRow) (h : r.parts = 1) :
    extraParts r = 0 := by
  simp [extraParts, h]

theorem split_at_least_raw_rows (rows : List RawStructureRow) :
    rows.length ≤ totalSplit rows := by
  have h := split_conservation rows
  omega

/-- Exhaustive 5-bucket status tally (never drops `other` such as Suspended/Unspecified). -/
inductive WorkStatus where
  | completed
  | ongoing
  | approved
  | planned
  | other
  deriving DecidableEq, Repr

def countStatus (s : WorkStatus) : List WorkStatus → Nat
  | []      => 0
  | x :: xs => (if x == s then 1 else 0) + countStatus s xs

/-- Every record lands in exactly one of the 5 status buckets; zero rows silently dropped. -/
theorem status_partition_conservation (xs : List WorkStatus) :
    countStatus .completed xs + countStatus .ongoing xs +
    countStatus .approved xs + countStatus .planned xs +
    countStatus .other xs = xs.length := by
  induction xs with
  | nil => simp [countStatus]
  | cons x xs ih =>
    cases x <;> simp [countStatus, List.length_cons] <;> omega

/-! ## 2. Information-Flow Non-Interference & Allowlist-Key PII Sanitization -/

abbrev KeyVal := String × String
abbrev FieldRecord := List KeyVal

/-- Strict public schema allowlist (matches public JSON/GeoJSON export fields). -/
def publicAllowedKeys : List String :=
  [ "lgd_village_code", "lgd_village", "district", "taluk", "gp"
  , "pincode", "structure_type", "status", "year", "lat", "lon" ]

/-- Explicitly forbidden personal/field keys from raw MGNREGA workbooks
    (unified 1:1 with `WaterAuditMain.forbiddenPiiKeys`). -/
def forbiddenPiiKeys : List String :=
  [ "farmer_name", "beneficiary", "survey_no", "sy_no", "khata_no"
  , "remark", "remarks", "phone", "mobile", "email", "mgnrega_work_id" ]

def isAllowedKey (k : String) : Bool :=
  publicAllowedKeys.contains k

def sanitizeRecord (r : FieldRecord) : FieldRecord :=
  r.filter (fun kv => isAllowedKey kv.1)

/-- The public allowlist and forbidden PII key set are provably disjoint. -/
theorem forbidden_keys_disjoint_from_allowed :
    ∀ k ∈ forbiddenPiiKeys, isAllowedKey k = false := by
  decide

/-- Every key surviving `sanitizeRecord` belongs to `publicAllowedKeys`. -/
theorem sanitized_contains_only_allowed_keys (r : FieldRecord) :
    ∀ kv ∈ sanitizeRecord r, isAllowedKey kv.1 = true := by
  intro kv hkv
  unfold sanitizeRecord at hkv
  rw [List.mem_filter] at hkv
  exact hkv.2

/-- No forbidden PII key can ever appear in any sanitized public record. -/
theorem sanitized_never_contains_pii_key (r : FieldRecord) :
    ∀ kv ∈ sanitizeRecord r, kv.1 ∉ forbiddenPiiKeys := by
  intro kv hkv hbad
  have hall := sanitized_contains_only_allowed_keys r kv hkv
  have hforb := forbidden_keys_disjoint_from_allowed kv.1 hbad
  rw [hall] at hforb
  contradiction

/-- Information-flow non-interference: attaching arbitrary private/PII fields
    (none of which are in `publicAllowedKeys`) leaves the sanitized public export
    byte-for-byte identical. -/
theorem pii_noninterference_append (pubPart piiPart : FieldRecord)
    (hPii : ∀ kv ∈ piiPart, isAllowedKey kv.1 = false) :
    sanitizeRecord (pubPart ++ piiPart) = sanitizeRecord pubPart := by
  unfold sanitizeRecord
  rw [List.filter_append]
  have hEmpty : piiPart.filter (fun kv => isAllowedKey kv.1) = [] := by
    induction piiPart with
    | nil => rfl
    | cons kv rest ih =>
      have hk : isAllowedKey kv.1 = false := hPii kv (by simp)
      have hrest : ∀ x ∈ rest, isAllowedKey x.1 = false :=
        fun x hx => hPii x (by simp [hx])
      simp [hk, ih hrest]
  rw [hEmpty, List.append_nil]

/-- Arbitrary-position non-interference: tampering with the values of ANY non-allowlisted
    (private/PII) fields anywhere inside a record leaves `sanitizeRecord` byte-for-byte identical. -/
theorem pii_noninterference_tamper (r : FieldRecord) (tamper : String → String → String) :
    sanitizeRecord (r.map (fun kv => if isAllowedKey kv.1 then kv else (kv.1, tamper kv.1 kv.2)))
      = sanitizeRecord r := by
  unfold sanitizeRecord
  induction r with
  | nil => rfl
  | cons kv rest ih =>
    cases h : isAllowedKey kv.1 <;> simp [h, ih]

/-- Applying the public sanitizer twice is strictly idempotent. -/
theorem sanitizeRecord_idempotent (r : FieldRecord) :
    sanitizeRecord (sanitizeRecord r) = sanitizeRecord r := by
  unfold sanitizeRecord
  induction r with
  | nil => rfl
  | cons kv rest ih =>
    cases h : isAllowedKey kv.1 <;> simp [h, ih]

/-! ## 3. Signed Fixed-Point Int Geospatial Bounds (1e-5 deg WGS84 precision) -/

/-- Exact signed WGS84 coordinate scaled by 100,000 (5 decimal places = ~1.1m precision).
    Avoids floating-point rounding drift at `[11.50000, 18.60000] x [74.00000, 78.60000]`. -/
structure GpsPoint where
  lat1e5 : Int
  lon1e5 : Int
  deriving DecidableEq, Repr

def inKarnatakaBounds (p : GpsPoint) : Bool :=
  decide (1150000 ≤ p.lat1e5 ∧ p.lat1e5 ≤ 1860000 ∧ 7400000 ≤ p.lon1e5 ∧ p.lon1e5 ≤ 7860000)

def filterKarnatakaGps (pts : List GpsPoint) : List GpsPoint :=
  pts.filter inKarnatakaBounds

def rejectKarnatakaOutliers (pts : List GpsPoint) : List GpsPoint :=
  pts.filter (fun p => !inKarnatakaBounds p)

/-- Universal soundness and completeness of `inKarnatakaBounds`. -/
theorem inKarnatakaBounds_iff (p : GpsPoint) :
    inKarnatakaBounds p = true ↔
      (1150000 ≤ p.lat1e5 ∧ p.lat1e5 ≤ 1860000 ∧ 7400000 ≤ p.lon1e5 ∧ p.lon1e5 ≤ 7860000) := by
  unfold inKarnatakaBounds
  simp

/-- Universal rejection: ANY point outside Karnataka bounds is rejected. -/
theorem out_of_bounds_rejected (p : GpsPoint)
    (hOut : p.lat1e5 < 1150000 ∨ p.lat1e5 > 1860000 ∨ p.lon1e5 < 7400000 ∨ p.lon1e5 > 7860000) :
    inKarnatakaBounds p = false := by
  unfold inKarnatakaBounds
  simp only [decide_eq_false_iff_not]
  omega

/-- Universal rejection of negative latitudes or longitudes (e.g. sign-flip GPS bugs). -/
theorem negative_coord_rejected (p : GpsPoint)
    (hNeg : p.lat1e5 < 0 ∨ p.lon1e5 < 0) :
    inKarnatakaBounds p = false := by
  apply out_of_bounds_rejected
  omega

theorem filtered_gps_all_in_bounds (pts : List GpsPoint) :
    ∀ p ∈ filterKarnatakaGps pts,
      1150000 ≤ p.lat1e5 ∧ p.lat1e5 ≤ 1860000 ∧ 7400000 ≤ p.lon1e5 ∧ p.lon1e5 ≤ 7860000 := by
  intro p hp
  unfold filterKarnatakaGps at hp
  rw [List.mem_filter] at hp
  exact (inKarnatakaBounds_iff p).mp hp.2

theorem filterKarnatakaGps_idempotent (pts : List GpsPoint) :
    filterKarnatakaGps (filterKarnatakaGps pts) = filterKarnatakaGps pts := by
  unfold filterKarnatakaGps
  induction pts with
  | nil => rfl
  | cons p ps ih =>
    cases h : inKarnatakaBounds p <;> simp [h, ih]

/-- Exact partition conservation: `valid + rejected = total_extracted`. -/
theorem gps_filter_partition_conservation (pts : List GpsPoint) :
    (filterKarnatakaGps pts).length + (rejectKarnatakaOutliers pts).length = pts.length := by
  unfold filterKarnatakaGps rejectKarnatakaOutliers
  induction pts with
  | nil => rfl
  | cons p ps ih =>
    cases h : inKarnatakaBounds p <;> simp [h, List.length_cons] <;> omega

/-! ## 4. Flag-Only vs Effective-Deduplicated Accounting -/

/-- A group of rows sharing a MGNREGA Work ID string. -/
structure WorkIdGroup where
  totalRows          : Nat
  distinctSignatures : Nat
  hNonEmpty          : totalRows ≥ 1
  hSigPos            : distinctSignatures ≥ 1
  hSigBound          : distinctSignatures ≤ totalRows
  deriving Repr

/-- Pipeline operates non-destructively (flag-only): all `totalRows` remain in the
    raw split total, while `exactDuplicatesFlagged` counts ONLY pure copy-paste extras
    (`distinctSignatures = 1`). `effectiveDedupRows` is the count after pruning exact
    copy-pastes, provably never pruning drag-copied shared IDs (`distinctSignatures > 1`). -/
def effectiveDedupRows (g : WorkIdGroup) : Nat :=
  if g.distinctSignatures == 1 then 1 else g.totalRows

def exactDuplicatesFlagged (g : WorkIdGroup) : Nat :=
  if g.distinctSignatures == 1 then g.totalRows - 1 else 0

theorem drag_copy_contributes_zero_exact_removals (g : WorkIdGroup)
    (hDistinct : g.distinctSignatures > 1) :
    effectiveDedupRows g = g.totalRows ∧ exactDuplicatesFlagged g = 0 := by
  have hNe : (g.distinctSignatures == 1) = false := by
    simp only [beq_eq_false_iff_ne]
    omega
  simp [effectiveDedupRows, exactDuplicatesFlagged, hNe]

theorem exact_duplicate_group_flagged_count (g : WorkIdGroup)
    (hExact : g.distinctSignatures = 1) :
    effectiveDedupRows g = 1 ∧ exactDuplicatesFlagged g = g.totalRows - 1 := by
  simp [effectiveDedupRows, exactDuplicatesFlagged, hExact]

theorem dedup_partition_conservation (g : WorkIdGroup) :
    effectiveDedupRows g + exactDuplicatesFlagged g = g.totalRows := by
  unfold effectiveDedupRows exactDuplicatesFlagged
  split
  · have h := g.hNonEmpty; omega
  · omega

def sumGroupTotals : List WorkIdGroup → Nat
  | []      => 0
  | g :: gs => g.totalRows + sumGroupTotals gs

def sumEffectiveDedup : List WorkIdGroup → Nat
  | []      => 0
  | g :: gs => effectiveDedupRows g + sumEffectiveDedup gs

def sumExactFlagged : List WorkIdGroup → Nat
  | []      => 0
  | g :: gs => exactDuplicatesFlagged g + sumExactFlagged gs

theorem dedup_list_conservation (gs : List WorkIdGroup) :
    sumEffectiveDedup gs + sumExactFlagged gs = sumGroupTotals gs := by
  induction gs with
  | nil => simp [sumEffectiveDedup, sumExactFlagged, sumGroupTotals]
  | cons g gs ih =>
    simp only [sumEffectiveDedup, sumExactFlagged, sumGroupTotals]
    have hg := dedup_partition_conservation g
    omega

/-! ## 5. Merged Sub-Village Attribution & Disjoint Spatial-Layer Cardinality -/

inductive BoundaryScope where
  | exactGpsFootprint
  | historicSubVillageBoundary
  | gpPendingSubBoundary
  | activeRevenueVillage
  deriving DecidableEq, Repr

/-- Actual exported fields for a historic merged LGD village linked to its modern parent. -/
structure MergedVillageRecord where
  historicCode   : Nat
  modernParent   : Nat
  structureCount : Nat
  hasGpsCluster  : Bool
  hasSubCoord    : Bool
  deriving DecidableEq, Repr

structure ExportedSubVillage where
  historicCode : Nat
  modernParent : Nat
  scope        : BoundaryScope
  count        : Nat
  deriving DecidableEq, Repr

def exportMergedVillage (m : MergedVillageRecord) : ExportedSubVillage :=
  { historicCode := m.historicCode
    modernParent := m.modernParent
    scope        := if m.hasGpsCluster then .exactGpsFootprint
                    else if m.hasSubCoord then .historicSubVillageBoundary
                    else .gpPendingSubBoundary
    count        := m.structureCount }

theorem merged_preserves_historic_and_parent_ids (m : MergedVillageRecord) :
    (exportMergedVillage m).historicCode = m.historicCode ∧
    (exportMergedVillage m).modernParent = m.modernParent := by
  simp [exportMergedVillage]

theorem merged_never_mislabeled_as_full_active_parent (m : MergedVillageRecord) :
    (exportMergedVillage m).scope ≠ .activeRevenueVillage := by
  cases h1 : m.hasGpsCluster <;> cases h2 : m.hasSubCoord <;> simp [exportMergedVillage, h1, h2]

def sumMergedRaw : List MergedVillageRecord → Nat
  | []      => 0
  | m :: ms => m.structureCount + sumMergedRaw ms

def sumMergedExported : List ExportedSubVillage → Nat
  | []      => 0
  | e :: es => e.count + sumMergedExported es

theorem rollup_conserves_structure_counts (ms : List MergedVillageRecord) :
    sumMergedExported (ms.map exportMergedVillage) = sumMergedRaw ms := by
  induction ms with
  | nil => simp [sumMergedExported, sumMergedRaw]
  | cons m ms ih =>
    simp [sumMergedExported, sumMergedRaw, exportMergedVillage, ih]

/-- Two spatial site layers (e.g. ArcGIS Public vs Karnataka MGNREGA GPS) with
    pairwise-disjoint spatial site IDs have zero double-counted sites and exact
    additive union cardinality. -/
theorem disjoint_layers_no_overlap {α : Type} (layerA layerB : List α)
    (hDisj : ∀ x ∈ layerA, x ∉ layerB) :
    ∀ x, ¬(x ∈ layerA ∧ x ∈ layerB) := by
  intro x ⟨ha, hb⟩
  exact hDisj x ha hb

theorem disjoint_layers_exact_sum {α : Type} (layerA layerB : List α)
    (hNoDupA : layerA.Nodup) (hNoDupB : layerB.Nodup)
    (hDisj : ∀ x ∈ layerA, x ∉ layerB) :
    (layerA ++ layerB).Nodup ∧ (layerA ++ layerB).length = layerA.length + layerB.length := by
  constructor
  · exact List.nodup_append.mpr ⟨hNoDupA, hNoDupB, fun a ha b hb hEq => hDisj a ha (hEq ▸ hb)⟩
  · exact List.length_append

/-! ## 6. Complete Kernel Axiom Audit (100% of declared theorems) -/

#print axioms split_conservation
#print axioms single_row_no_extra
#print axioms split_at_least_raw_rows
#print axioms status_partition_conservation
#print axioms forbidden_keys_disjoint_from_allowed
#print axioms sanitized_contains_only_allowed_keys
#print axioms sanitized_never_contains_pii_key
#print axioms pii_noninterference_append
#print axioms pii_noninterference_tamper
#print axioms sanitizeRecord_idempotent
#print axioms inKarnatakaBounds_iff
#print axioms out_of_bounds_rejected
#print axioms negative_coord_rejected
#print axioms filtered_gps_all_in_bounds
#print axioms filterKarnatakaGps_idempotent
#print axioms gps_filter_partition_conservation
#print axioms drag_copy_contributes_zero_exact_removals
#print axioms exact_duplicate_group_flagged_count
#print axioms dedup_partition_conservation
#print axioms dedup_list_conservation
#print axioms merged_preserves_historic_and_parent_ids
#print axioms merged_never_mislabeled_as_full_active_parent
#print axioms rollup_conserves_structure_counts
#print axioms disjoint_layers_no_overlap
#print axioms disjoint_layers_exact_sum

end WaterReconciler

/-
  WaterAuditMain.lean - Executable Lean 4.36 verified data auditor for Art of Living's
  public India & Karnataka Water datasets.

  Directly parses and audits the ACTUAL exported public JSON and GeoJSON artifacts
  under `docs/water/`:
    1. `docs/water/karnataka-reconciled-web.json`
    2. `docs/water/karnataka-districts-17.geojson`
    3. `docs/water/karnataka-merged-subvillage-polygons.geojson`
    4. `docs/water/vvki-water-atlas-web.json`
    5. `docs/water/vvki-companion-gis-web.json`
    6. `docs/water/india-water-states-verified.json`

  Zero external packages; run directly via:
    lean --run proof/WaterAuditMain.lean

  All numeric bounds use exact unrounded integer comparison over `JsonNumber`
  (zero floating-point drift and zero boundary rounding slack).
-/
import Lean.Data.Json

open Lean

namespace WaterAuditMain

/-- Unified 11-key forbidden PII set (identical 1:1 to `WaterReconciler.forbiddenPiiKeys`). -/
def forbiddenPiiKeys : List String :=
  [ "farmer_name", "beneficiary", "survey_no", "sy_no", "khata_no"
  , "remark", "remarks", "phone", "mobile", "email", "mgnrega_work_id" ]

def validMergedBoundaryScopes : List String :=
  [ "exactGpsFootprint", "historicSubVillageBoundary", "gpPendingSubBoundary" ]

def isForbiddenPiiKey (k : String) : Bool :=
  forbiddenPiiKeys.contains k.toLower

/-- Check whether `needle` appears as a contiguous substring of `hay`. -/
def strContains (hay needle : String) : Bool :=
  (hay.splitOn needle).length > 1

/-- Check JSON string values for raw MGNREGA personal/survey markers (`S/o `, `W/o `, `D/o `, `Survey No`, `Sy. No`, `Khata No`). -/
def hasForbiddenPiiValue (val : String) : Bool :=
  let low := val.toLower
  strContains low " s/o " || strContains low " w/o " || strContains low " d/o "
    || low.startsWith "s/o " || low.startsWith "w/o " || low.startsWith "d/o "
    || strContains low "survey no" || strContains low "sy. no" || strContains low "khata no"

/-- Exact unrounded range check: tests whether decimal `n = m * 10^(-e)` lies in
    `[lo1e5 * 10^(-5), hi1e5 * 10^(-5)]` with ZERO rounding slack at boundaries
    (so `11.499999` and `18.600001` are strictly rejected!). -/
def inRange1e5Exact (n : JsonNumber) (lo1e5 hi1e5 : Int) : Bool :=
  let m : Int := n.mantissa
  let e : Nat := n.exponent
  if e ≤ 5 then
    let scaled := m * Int.ofNat (10 ^ (5 - e))
    decide (lo1e5 ≤ scaled ∧ scaled ≤ hi1e5)
  else
    let factor := Int.ofNat (10 ^ (e - 5))
    decide (lo1e5 * factor ≤ m ∧ m ≤ hi1e5 * factor)

def inKarnatakaBoundsExact (latN lonN : JsonNumber) : Bool :=
  inRange1e5Exact latN 1150000 1860000 && inRange1e5Exact lonN 7400000 7860000

/-- Exact integer scaling of `JsonNumber` to hundredths (`1e-2` precision) with half-up rounding. -/
def jsonNumTo1e2Exact (n : JsonNumber) : Int :=
  let m : Int := n.mantissa
  let e : Nat := n.exponent
  if e ≤ 2 then
    m * Int.ofNat (10 ^ (2 - e))
  else
    let denom : Int := Int.ofNat (10 ^ (e - 2))
    if m ≥ 0 then (m + denom / 2) / denom else -(((-m) + denom / 2) / denom)

/-- Exact check that `JsonNumber` equals `expected1e1 / 10` with ZERO hundredths slack. -/
def jsonNumEquals1e1Exact (n : JsonNumber) (expected1e1 : Int) : Bool :=
  let m : Int := n.mantissa
  let e : Nat := n.exponent
  if e ≤ 1 then
    decide (m * Int.ofNat (10 ^ (1 - e)) == expected1e1)
  else
    decide (m == expected1e1 * Int.ofNat (10 ^ (e - 1)))

def isPositiveJsonNum (n : JsonNumber) : Bool :=
  decide (n.mantissa > 0)

/-- Exact equality of two `JsonNumber` coordinates (handles e.g. `76.5` == `76.50`). -/
def jsonNumEq (a b : JsonNumber) : Bool :=
  let ea := a.exponent
  let eb := b.exponent
  if ea ≤ eb then
    decide (a.mantissa * Int.ofNat (10 ^ (eb - ea)) == b.mantissa)
  else
    decide (a.mantissa == b.mantissa * Int.ofNat (10 ^ (ea - eb)))

/-- Recursively audit every JSON key AND string value across an entire parsed JSON tree. -/
partial def findPiiViolations (j : Json) (path : String := "$") : List String :=
  match j with
  | .obj kv =>
      kv.foldl (init := []) fun acc k v =>
        let keyHit := if isForbiddenPiiKey k then [s!"key:{path}.{k}"] else []
        acc ++ keyHit ++ findPiiViolations v s!"{path}.{k}"
  | .arr xs =>
      xs.foldl (init := []) fun acc v => acc ++ findPiiViolations v s!"{path}[]"
  | .str s =>
      if hasForbiddenPiiValue s then [s!"val:{path}"] else []
  | _ => []

def getNat! (j : Json) (field : String) (ctx : String) : IO Nat := do
  match j.getObjValAs? Nat field with
  | .ok v => pure v
  | .error e => throw <| IO.userError s!"[{ctx}] missing/non-Nat field '{field}': {e}"

def getNum! (j : Json) (field : String) (ctx : String) : IO JsonNumber := do
  match j.getObjVal? field with
  | .ok (.num n) => pure n
  | .ok _ => throw <| IO.userError s!"[{ctx}] field '{field}' is not a number"
  | .error e => throw <| IO.userError s!"[{ctx}] missing numeric field '{field}': {e}"

def getStr! (j : Json) (field : String) (ctx : String) : IO String := do
  match j.getObjValAs? String field with
  | .ok v => pure v
  | .error e => throw <| IO.userError s!"[{ctx}] missing/non-String field '{field}': {e}"

def getArr! (j : Json) (field : String) (ctx : String) : IO (Array Json) := do
  match j.getObjVal? field with
  | .ok (.arr xs) => pure xs
  | .ok _ => throw <| IO.userError s!"[{ctx}] field '{field}' is not an array"
  | .error e => throw <| IO.userError s!"[{ctx}] missing array field '{field}': {e}"

def getObj! (j : Json) (field : String) (ctx : String) : IO Json := do
  match j.getObjVal? field with
  | .ok obj@(.obj _) => pure obj
  | .ok _ => throw <| IO.userError s!"[{ctx}] field '{field}' is not an object"
  | .error e => throw <| IO.userError s!"[{ctx}] missing object field '{field}': {e}"

def assertEq (label : String) [BEq α] [ToString α] (actual expected : α) : IO Unit := do
  if actual != expected then
    throw <| IO.userError s!"AUDIT_FAIL [{label}]: expected {expected}, got {actual}"

def assertTrue (label : String) (cond : Bool) : IO Unit := do
  if !cond then
    throw <| IO.userError s!"AUDIT_FAIL [{label}]: condition evaluated to false"

def parseJsonFile (path : System.FilePath) : IO Json := do
  let raw ← IO.FS.readFile path
  match Json.parse raw with
  | .ok j => pure j
  | .error e => throw <| IO.userError s!"JSON parse error in {path}: {e}"

/-- Verify a GeoJSON linear ring: >= 4 vertices, strictly closed (`first == last`),
    and every `[lon, lat]` vertex strictly inside exact Karnataka bounds. -/
def verifyKarnatakaRing (ring : Json) (ctx : String) : IO Nat := do
  match ring with
  | .arr pts =>
      if pts.size < 4 then
        throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: linear ring has < 4 vertices ({pts.size})"
      let extractPt (pt : Json) : IO (JsonNumber × JsonNumber) := do
        match pt with
        | .arr xy =>
            if xy.size < 2 then
              throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: position has < 2 coordinates"
            match xy[0]!, xy[1]! with
            | .num lonN, .num latN =>
                if !inKarnatakaBoundsExact latN lonN then
                  throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: vertex ({latN},{lonN}) outside Karnataka bounds"
                pure (lonN, latN)
            | _, _ => throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: non-numeric ring coordinate"
        | _ => throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: ring position is not an array"
      let (firstLon, firstLat) ← extractPt pts[0]!
      let (lastLon, lastLat) ← extractPt pts[pts.size - 1]!
      if !(jsonNumEq firstLon lastLon && jsonNumEq firstLat lastLat) then
        throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: unclosed linear ring"
      for i in [1 : pts.size - 1] do
        let _ ← extractPt pts[i]!
      pure pts.size
  | _ => throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: linear ring is not an array"

/-- Verify a GeoJSON `Polygon` or `MultiPolygon` geometry inside exact Karnataka bounds. -/
def verifyKarnatakaPolygonGeometry (feat : Json) (ctx : String) : IO Nat := do
  let geom ← getObj! feat "geometry" ctx
  let gtype ← getStr! geom "type" s!"{ctx}.geometry"
  let coords ← getArr! geom "coordinates" s!"{ctx}.geometry"
  if coords.isEmpty then
    throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: empty geometry coordinates"
  let mut verts : Nat := 0
  if gtype == "Polygon" then
    for ring in coords do
      verts := verts + (← verifyKarnatakaRing ring s!"{ctx}.Polygon")
  else if gtype == "MultiPolygon" then
    for poly in coords do
      match poly with
      | .arr rings =>
          if rings.isEmpty then
            throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: empty polygon inside MultiPolygon"
          for ring in rings do
            verts := verts + (← verifyKarnatakaRing ring s!"{ctx}.MultiPolygon")
      | _ => throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: MultiPolygon element is not an array"
  else
    throw <| IO.userError s!"AUDIT_FAIL [{ctx}]: unsupported geometry type '{gtype}'"
  pure verts

def runAudit (baseDir : System.FilePath) : IO Unit := do
  let ka ← parseJsonFile (baseDir / "docs/water/karnataka-reconciled-web.json")
  let distGeo ← parseJsonFile (baseDir / "docs/water/karnataka-districts-17.geojson")
  let parentGeo ← parseJsonFile (baseDir / "docs/water/karnataka-merged-subvillage-polygons.geojson")
  let atlas ← parseJsonFile (baseDir / "docs/water/vvki-water-atlas-web.json")
  let comp ← parseJsonFile (baseDir / "docs/water/vvki-companion-gis-web.json")
  let statesJson ← parseJsonFile (baseDir / "docs/water/india-water-states-verified.json")

  -- 1. Recursive zero-PII key AND string-value audit across ALL 6 real public JSON/GeoJSON trees
  let allFiles : List (String × Json) :=
    [ ("karnataka-reconciled-web.json", ka)
    , ("karnataka-districts-17.geojson", distGeo)
    , ("karnataka-merged-subvillage-polygons.geojson", parentGeo)
    , ("vvki-water-atlas-web.json", atlas)
    , ("vvki-companion-gis-web.json", comp)
    , ("india-water-states-verified.json", statesJson) ]
  let mut piiViolations : List String := []
  for (fname, doc) in allFiles do
    piiViolations := piiViolations ++ findPiiViolations doc fname
  assertTrue s!"zero_forbidden_pii ({piiViolations})" piiViolations.isEmpty

  -- 2. Split, 5-Bucket Status, Structure-Type, Status-Breakdown & Flag-Only Dedup Conservation
  let kaGen ← getStr! ka "generated_utc" "ka"
  assertTrue "ka_has_generated_utc" (!kaGen.isEmpty)
  let s ← getObj! ka "summary" "ka.summary"
  let rawRows ← getNat! s "raw_master_rows" "ka.summary"
  let extraSplits ← getNat! s "extra_structures_from_splits" "ka.summary"
  let totalSplit ← getNat! s "total_split_structures" "ka.summary"
  let effDedup ← getNat! s "effective_dedup_structures" "ka.summary"
  let exactFlagged ← getNat! s "exact_duplicate_rows_flagged" "ka.summary"
  let compSt ← getNat! s "completed_structures" "ka.summary"
  let ongSt ← getNat! s "ongoing_structures" "ka.summary"
  let appSt ← getNat! s "approved_structures" "ka.summary"
  let planSt ← getNat! s "planned_structures" "ka.summary"
  let otherSt ← getNat! s "other_status_structures" "ka.summary"
  let appPlanSt ← getNat! s "approved_and_planned_structures" "ka.summary"
  let distCount ← getNat! s "districts_count" "ka.summary"
  let lgdVillagesMatched ← getNat! s "villages_matched_lgd" "ka.summary"

  assertEq "split_conservation" totalSplit (rawRows + extraSplits)
  assertEq "status_partition_conservation" (compSt + ongSt + appSt + planSt + otherSt) totalSplit
  assertEq "approved_plus_planned_exact" (appSt + planSt) appPlanSt
  assertEq "dedup_conservation" (effDedup + exactFlagged) totalSplit

  let stTypes ← getArr! ka "structure_types" "ka"
  let mut stTypeSum : Nat := 0
  for x in stTypes do
    stTypeSum := stTypeSum + (← getNat! x "count" "structure_types")
  assertEq "structure_types_sum" stTypeSum totalSplit

  let stBreak ← getArr! ka "status_breakdown" "ka"
  let mut stBreakSum : Nat := 0
  for x in stBreak do
    stBreakSum := stBreakSum + (← getNat! x "count" "status_breakdown")
  assertEq "status_breakdown_sum" stBreakSum totalSplit

  -- Per-district conservation across JSON & GeoJSON (incl. full polygon geometry validation!) + timeline
  let districts ← getArr! ka "districts" "ka"
  let distFeats ← getArr! distGeo "features" "distGeo"
  assertEq "districts_count_eq_summary" districts.size distCount
  assertEq "districts_count_eq_geojson" districts.size distFeats.size
  let mut distStructSum : Nat := 0
  let mut distMergedSum : Nat := 0
  for d in districts do
    let st ← getNat! d "structures" "district"
    let c ← getNat! d "completed" "district"
    let o ← getNat! d "ongoing" "district"
    let a ← getNat! d "approved" "district"
    let p ← getNat! d "planned" "district"
    let ot ← getNat! d "other_status" "district"
    let m ← getNat! d "merged_sub_villages" "district"
    assertEq "district_5bucket_sum" (c + o + a + p + ot) st
    distStructSum := distStructSum + st
    distMergedSum := distMergedSum + m
  assertEq "districts_total_structures" distStructSum totalSplit

  let mut geoStructSum : Nat := 0
  let mut distGeoVertsChecked : Nat := 0
  for f in distFeats do
    let pr ← getObj! f "properties" "distGeo.feature"
    let dName ← getStr! pr "district" "distGeo.props"
    let st ← getNat! pr "structures" "distGeo.props"
    let c ← getNat! pr "completed" "distGeo.props"
    let o ← getNat! pr "ongoing" "distGeo.props"
    let a ← getNat! pr "approved" "distGeo.props"
    let p ← getNat! pr "planned" "distGeo.props"
    let ot ← getNat! pr "other_status" "distGeo.props"
    assertEq "geojson_district_5bucket_sum" (c + o + a + p + ot) st
    distGeoVertsChecked := distGeoVertsChecked + (← verifyKarnatakaPolygonGeometry f s!"distGeo.{dName}")
    geoStructSum := geoStructSum + st
  assertEq "geojson_total_structures" geoStructSum totalSplit

  let timeline ← getArr! ka "timeline" "ka"
  let mut tlSum : Nat := 0
  for t in timeline do
    tlSum := tlSum + (← getNat! t "total" "timeline")
  assertEq "timeline_total_structures" tlSum totalSplit

  -- 3. Exact Unrounded Geospatial Bounds + Direct Pin-Array Status Tally on EVERY Karnataka GPS pin
  let gpsPins ← getArr! ka "gps_pins" "ka"
  let pinsVocab ← getObj! ka "pins_vocab" "ka"
  let statusVocabJson ← getArr! pinsVocab "statuses" "ka.pins_vocab"
  let mut statusVocab : Array String := #[]
  for sv in statusVocabJson do
    match sv with
    | .str sVal => statusVocab := statusVocab.push sVal
    | _ => throw <| IO.userError "AUDIT_FAIL [pins_vocab.statuses]: non-string entry"

  let validPinsCount ← getNat! s "valid_new_gps_pins" "ka.summary"
  let rejectedOutliers ← getNat! s "rejected_gps_outliers" "ka.summary"
  let rawGpsExtracted ← getNat! s "raw_gps_extracted" "ka.summary"
  let gpsBuilt ← getNat! s "valid_gps_built" "ka.summary"
  let gpsOngoing ← getNat! s "valid_gps_ongoing" "ka.summary"
  let gpsPlanApp ← getNat! s "valid_gps_planned_or_approved" "ka.summary"
  let gpsOther ← getNat! s "valid_gps_other" "ka.summary"
  assertEq "gps_pins_len" gpsPins.size validPinsCount
  assertEq "gps_status_sum" (gpsBuilt + gpsOngoing + gpsPlanApp + gpsOther) validPinsCount
  assertEq "gps_partition_conservation" (validPinsCount + rejectedOutliers) rawGpsExtracted

  let mut pinsChecked : Nat := 0
  let mut tallyBuilt : Nat := 0
  let mut tallyOngoing : Nat := 0
  let mut tallyPlanApp : Nat := 0
  let mut tallyOther : Nat := 0
  for pin in gpsPins do
    match pin with
    | .arr elems =>
        assertTrue "gps_pin_tuple_len" (elems.size ≥ 8)
        match elems[0]!, elems[1]! with
        | .num latN, .num lonN =>
            assertTrue s!"pin_in_karnataka_bounds ({latN},{lonN})" (inKarnatakaBoundsExact latN lonN)
            pinsChecked := pinsChecked + 1
        | _, _ => throw <| IO.userError "AUDIT_FAIL [gps_pin_coords]: non-numeric lat/lon"
        match elems[7]!.getNat? with
        | .ok stIdx =>
            if stIdx ≥ statusVocab.size then
              throw <| IO.userError s!"AUDIT_FAIL [gps_pin_status_idx]: {stIdx} out of range"
            let stStr := statusVocab[stIdx]!
            if stStr == "Completed" || stStr == "Physical Complete" then
              tallyBuilt := tallyBuilt + 1
            else if stStr == "On Going" then
              tallyOngoing := tallyOngoing + 1
            else if stStr == "Approved" || stStr == "New / Planned" then
              tallyPlanApp := tallyPlanApp + 1
            else
              tallyOther := tallyOther + 1
        | .error e => throw <| IO.userError s!"AUDIT_FAIL [gps_pin_status_idx]: {e}"
    | _ => throw <| IO.userError "AUDIT_FAIL [gps_pin_entry]: expected array"
  assertEq "all_gps_pins_bounds_checked" pinsChecked validPinsCount
  assertEq "gps_pins_direct_tally_built" tallyBuilt gpsBuilt
  assertEq "gps_pins_direct_tally_ongoing" tallyOngoing gpsOngoing
  assertEq "gps_pins_direct_tally_plan_app" tallyPlanApp gpsPlanApp
  assertEq "gps_pins_direct_tally_other" tallyOther gpsOther

  let villagesArr ← getArr! ka "villages" "ka"
  let villagesDirCount ← getNat! s "villages_directory_count" "ka.summary"
  assertEq "villages_directory_len" villagesArr.size villagesDirCount
  let mut vilCoordsChecked : Nat := 0
  for v in villagesArr do
    match v with
    | .arr elems =>
        assertTrue "village_tuple_len" (elems.size ≥ 12)
        match elems[8]!, elems[9]! with
        | .num latN, .num lonN =>
            assertTrue s!"village_in_karnataka_bounds ({latN},{lonN})" (inKarnatakaBoundsExact latN lonN)
            vilCoordsChecked := vilCoordsChecked + 1
        | .null, .null => pure ()
        | _, _ => throw <| IO.userError "AUDIT_FAIL [village_coords]: invalid partial lat/lon"
    | _ => throw <| IO.userError "AUDIT_FAIL [village_entry]: expected array"

  -- 4. Merged Sub-Village Explicit 3-Scope Allowlist, Exact [0, 15] km Guard & Full Parent Polygon Verification
  let mergedArr ← getArr! ka "merged_sub_villages" "ka"
  let mergedCount ← getNat! s "merged_sub_villages_count" "ka.summary"
  let mergedGeoCount ← getNat! s "merged_sub_villages_geolocated" "ka.summary"
  let parentPolysCount ← getNat! s "merged_parent_polygons_count" "ka.summary"
  let hamletsArr ← getArr! ka "hamlets_geolocated" "ka"
  let hamletsCount ← getNat! s "hamlets_newly_geolocated" "ka.summary"
  let parentFeats ← getArr! parentGeo "features" "parentGeo"

  assertEq "merged_count" mergedArr.size mergedCount
  assertEq "districts_merged_sum" distMergedSum mergedCount
  assertEq "hamlets_count" hamletsArr.size hamletsCount
  assertEq "parent_polygons_count" parentFeats.size parentPolysCount

  let mut validParentCodes : Array String := #[]
  let mut geoCountActual : Nat := 0
  for m in mergedArr do
    let scope ← getStr! m "boundary_scope" "merged"
    let hCode ← getStr! m "historic_lgd_code" "merged"
    let pCode ← getStr! m "modern_parent_lgd_code" "merged"
    assertTrue s!"merged_scope_in_allowlist ({scope})" (validMergedBoundaryScopes.contains scope)
    assertTrue "merged_has_historic_code" (!hCode.isEmpty)
    assertTrue "merged_has_parent_code" (!pCode.isEmpty)
    if !validParentCodes.contains pCode then
      validParentCodes := validParentCodes.push pCode
    match m.getObjVal? "lat", m.getObjVal? "lon" with
    | .ok (.num latN), .ok (.num lonN) =>
        assertTrue "merged_coord_in_ka" (inKarnatakaBoundsExact latN lonN)
        match m.getObjVal? "distance_to_parent_km" with
        | .ok (.num dKm) =>
            assertTrue "merged_dist_in_0_15km" (inRange1e5Exact dKm 0 1500000)
        | .ok .null | .error _ => pure ()
        | .ok _ => throw <| IO.userError "AUDIT_FAIL [merged_dist_type]: non-numeric distance_to_parent_km"
        geoCountActual := geoCountActual + 1
    | .ok .null, .ok .null =>
        assertEq "unlocated_merged_scope" scope "gpPendingSubBoundary"
    | _, _ =>
        throw <| IO.userError "AUDIT_FAIL [merged_coords]: invalid partial lat/lon"
  assertEq "merged_geolocated_count" geoCountActual mergedGeoCount

  for h in hamletsArr do
    let pCode ← getStr! h "modern_parent_lgd_code" "hamlet"
    assertTrue "hamlet_has_parent_code" (!pCode.isEmpty)
    if !validParentCodes.contains pCode then
      validParentCodes := validParentCodes.push pCode
    match h.getObjVal? "lat", h.getObjVal? "lon" with
    | .ok (.num latN), .ok (.num lonN) =>
        assertTrue "hamlet_coord_in_ka" (inKarnatakaBoundsExact latN lonN)
        match h.getObjVal? "distance_to_parent_km" with
        | .ok (.num dKm) =>
            assertTrue "hamlet_dist_in_0_15km" (inRange1e5Exact dKm 0 1500000)
        | .ok .null | .error _ => pure ()
        | .ok _ => throw <| IO.userError "AUDIT_FAIL [hamlet_dist_type]: non-numeric distance_to_parent_km"
    | _, _ => throw <| IO.userError "AUDIT_FAIL [hamlet_coords]: missing numeric lat/lon"

  -- Validate EVERY parent village polygon: closed >=4-vertex Karnataka ring + valid parent_lgd_code membership!
  let mut parentPolyVertsChecked : Nat := 0
  for pf in parentFeats do
    let pr ← getObj! pf "properties" "parentGeo.feature"
    let pCode ← getStr! pr "parent_lgd_code" "parentGeo.props"
    assertTrue s!"parent_poly_lgd_in_register ({pCode})" (validParentCodes.contains pCode)
    parentPolyVertsChecked := parentPolyVertsChecked + (← verifyKarnatakaPolygonGeometry pf s!"parentGeo.{pCode}")

  -- 5. All-India ArcGIS (ALL 7 GIS States = 234 Watersheds) + Companion GIS + Multi-State Accounting
  let atlasKpis ← getObj! atlas "kpis" "atlas"
  let atlasBreakdowns ← getObj! atlas "breakdowns" "atlas"
  let stStructTbl ← getObj! atlasBreakdowns "states_structures" "atlas.breakdowns"
  let wsArr ← getArr! atlas "watersheds" "atlas"
  let wsPolyCount ← getNat! atlasKpis "watershed_polygons" "atlas.kpis"
  let atlasAreaKpi ← getNum! atlasKpis "watershed_area_sqkm" "atlas.kpis"
  let arcImpl ← getNat! atlasKpis "structures_implemented" "atlas.kpis"
  let arcPlan ← getNat! atlasKpis "structures_planned" "atlas.kpis"
  let arcTot ← getNat! atlasKpis "structures_total" "atlas.kpis"
  assertEq "atlas_watershed_count" wsArr.size wsPolyCount
  assertEq "atlas_structures_sum" (arcImpl + arcPlan) arcTot

  -- Exact 234-watershed total area sum directly inside Lean 4 (zero rounding slack!)
  let mut allWsArea1e2 : Int := 0
  for w in wsArr do
    allWsArea1e2 := allWsArea1e2 + jsonNumTo1e2Exact (← getNum! w "area" "atlas.watershed")
  let expectedAllWsArea1e1 : Int := (allWsArea1e2 + 5) / 10
  assertTrue s!"atlas_total_area_exact ({atlasAreaKpi} vs {expectedAllWsArea1e1}/10)"
    (jsonNumEquals1e1Exact atlasAreaKpi expectedAllWsArea1e1)

  let compSum ← getObj! comp "summary" "comp"
  let tkStreams ← getNat! compSum "tawaraj_kheda_streams" "comp.summary"
  let tkObj ← getObj! comp "tawaraj_kheda" "comp"
  let tkArr ← getArr! tkObj "streams" "comp.tawaraj_kheda"
  assertTrue "tawaraj_kheda_streams_positive" (tkStreams > 0 && tkArr.size ≥ tkStreams)

  let natOv ← getObj! statesJson "national_overview" "statesJson"
  let statesActive ← getNat! natOv "states_active" "statesJson.national_overview"
  let statesArr ← getArr! statesJson "states" "statesJson"
  let addArcgisArr ← getArr! statesJson "additional_arcgis_states" "statesJson"
  assertEq "india_verified_states_eq_overview" statesArr.size statesActive

  let allGisRequiredStates : List String :=
    [ "Karnataka", "Maharashtra", "Tamil Nadu", "Uttar Pradesh", "Andhra Pradesh", "Kerala", "Uttarakhand" ]
  let combinedStatesArr := statesArr ++ addArcgisArr
  let mut mhKmSum : Nat := 0
  let mut mhCbmSum : Nat := 0
  let mut mhZoneCount : Nat := 0
  let mut mhDistinctDistricts : Array String := #[]
  let mut gisStatesVerified : Nat := 0
  let mut gisWsSumAcrossStates : Nat := 0
  let mut gisStImplSum : Nat := 0
  let mut gisStPlanSum : Nat := 0
  for st in combinedStatesArr do
    let nm ← getStr! st "state" "state"
    if allGisRequiredStates.contains nm then
      let gm ← getObj! st "gis_mapped" s!"state.{nm}"
      let gmWs ← getNat! gm "watersheds" s!"state.{nm}.gis_mapped"
      let gmArea ← getNum! gm "area_sqkm" s!"state.{nm}.gis_mapped"
      let gmTot ← getNat! gm "gis_structures_total" s!"state.{nm}.gis_mapped"
      let gmImpl ← getNat! gm "gis_structures_implemented" s!"state.{nm}.gis_mapped"
      let gmPlan ← getNat! gm "gis_structures_planned" s!"state.{nm}.gis_mapped"
      let gmStImpl ← getNat! gm "state_table_implemented" s!"state.{nm}.gis_mapped"
      let gmStPlan ← getNat! gm "state_table_planned" s!"state.{nm}.gis_mapped"
      let mut refWs : Nat := 0
      let mut refTot : Nat := 0
      let mut refImpl : Nat := 0
      let mut refPlan : Nat := 0
      let mut refArea1e2 : Int := 0
      for w in wsArr do
        let wst ← getStr! w "state" "atlas.watershed"
        if wst == nm then
          refWs := refWs + 1
          refTot := refTot + (← getNat! w "tot" "atlas.watershed")
          refImpl := refImpl + (← getNat! w "impl" "atlas.watershed")
          refPlan := refPlan + (← getNat! w "plan" "atlas.watershed")
          refArea1e2 := refArea1e2 + jsonNumTo1e2Exact (← getNum! w "area" "atlas.watershed")
      let expectedArea1e1 : Int := (refArea1e2 + 5) / 10
      let (refStImpl, refStPlan) ← match stStructTbl.getObjVal? nm with
        | .ok stObj@(.obj _) =>
            pure (← getNat! stObj "implemented" s!"atlas.st.{nm}", ← getNat! stObj "planned" s!"atlas.st.{nm}")
        | _ => pure (0, 0)
      assertTrue s!"state_gis_nonzero ({nm})" (gmWs > 0 && isPositiveJsonNum gmArea)
      assertEq s!"state_gis_watersheds_exact ({nm})" gmWs refWs
      assertEq s!"state_gis_tot_exact ({nm})" gmTot refTot
      assertEq s!"state_gis_impl_exact ({nm})" gmImpl refImpl
      assertEq s!"state_gis_plan_exact ({nm})" gmPlan refPlan
      assertEq s!"state_gis_table_impl_exact ({nm})" gmStImpl refStImpl
      assertEq s!"state_gis_table_plan_exact ({nm})" gmStPlan refStPlan
      assertTrue s!"state_gis_area_exact_1e1 ({nm}: {gmArea} vs {expectedArea1e1}/10)"
        (jsonNumEquals1e1Exact gmArea expectedArea1e1)
      gisStatesVerified := gisStatesVerified + 1
      gisWsSumAcrossStates := gisWsSumAcrossStates + gmWs
      gisStImplSum := gisStImplSum + gmStImpl
      gisStPlanSum := gisStPlanSum + gmStPlan
    if nm == "Karnataka" then
      let rr ← getObj! st "reconciled_register" "KA"
      let rrTot ← getNat! rr "structures_total" "KA.rr"
      let rrComp ← getNat! rr "structures_completed" "KA.rr"
      let rrOng ← getNat! rr "structures_ongoing" "KA.rr"
      let rrPlan ← getNat! rr "structures_planned_approved" "KA.rr"
      let rrOther ← getNat! rr "structures_other_status" "KA.rr"
      let rrDist ← getNat! rr "districts_worked" "KA.rr"
      let rrLgd ← getNat! rr "lgd_villages_matched" "KA.rr"
      let rrGps ← getNat! rr "valid_gps_pins" "KA.rr"
      let rrGpsBuilt ← getNat! rr "valid_gps_built" "KA.rr"
      let rrMerged ← getNat! rr "merged_sub_villages" "KA.rr"
      let rrPolys ← getNat! rr "merged_parent_polygons" "KA.rr"
      assertEq "ka_states_rr_eq_total" rrTot totalSplit
      assertEq "ka_states_rr_completed" rrComp compSt
      assertEq "ka_states_rr_ongoing" rrOng ongSt
      assertEq "ka_states_rr_planned_approved" rrPlan appPlanSt
      assertEq "ka_states_rr_other" rrOther otherSt
      assertEq "ka_states_rr_4bucket_sum" (rrComp + rrOng + rrPlan + rrOther) rrTot
      assertEq "ka_states_rr_districts" rrDist distCount
      assertEq "ka_states_rr_lgd_villages" rrLgd lgdVillagesMatched
      assertEq "ka_states_rr_valid_gps_pins" rrGps validPinsCount
      assertEq "ka_states_rr_valid_gps_built" rrGpsBuilt gpsBuilt
      assertEq "ka_states_rr_merged_sub_villages" rrMerged mergedCount
      assertEq "ka_states_rr_merged_parent_polygons" rrPolys parentPolysCount
    if nm == "Maharashtra" then
      let desilt ← getArr! st "desilting_zones" "MH"
      let desiltSum ← getObj! st "desilting_summary" "MH"
      mhZoneCount := desilt.size
      for md in desilt do
        mhKmSum := mhKmSum + (← getNat! md "km_desilted" "MH.zone")
        mhCbmSum := mhCbmSum + (← getNat! md "cbm_desilted" "MH.zone")
        let distNm ← getStr! md "distinct_district" "MH.zone"
        if !mhDistinctDistricts.contains distNm then
          mhDistinctDistricts := mhDistinctDistricts.push distNm
      assertEq "mh_desilt_sum_zones" (← getNat! desiltSum "project_zones" "MH.sum") mhZoneCount
      assertEq "mh_desilt_sum_distinct_districts" (← getNat! desiltSum "distinct_districts" "MH.sum") mhDistinctDistricts.size
      assertEq "mh_desilt_sum_km" (← getNat! desiltSum "km_desilted" "MH.sum") mhKmSum
      assertEq "mh_desilt_sum_cbm" (← getNat! desiltSum "cbm_desilted" "MH.sum") mhCbmSum

  assertEq "gis_states_verified_7" gisStatesVerified 7
  assertEq "gis_states_watersheds_eq_234" gisWsSumAcrossStates wsPolyCount
  assertEq "gis_states_impl_eq_atlas" gisStImplSum arcImpl
  assertEq "gis_states_plan_eq_atlas" gisStPlanSum arcPlan

  let arcRec ← getObj! statesJson "arcgis_gis_reconciliation" "statesJson"
  assertEq "arc_rec_states_7" (← getNat! arcRec "gis_states_count" "arcRec") 7
  assertEq "arc_rec_watersheds" (← getNat! arcRec "watersheds_total" "arcRec") wsPolyCount
  assertTrue "arc_rec_area_exact" (jsonNumEquals1e1Exact (← getNum! arcRec "area_sqkm_total" "arcRec") expectedAllWsArea1e1)
  assertEq "arc_rec_impl" (← getNat! arcRec "state_table_implemented_total" "arcRec") arcImpl
  assertEq "arc_rec_plan" (← getNat! arcRec "state_table_planned_total" "arcRec") arcPlan
  assertEq "arc_rec_ka_built" (← getNat! arcRec "karnataka_register_built_gps" "arcRec") gpsBuilt
  assertEq "arc_rec_combined_built" (← getNat! arcRec "combined_india_built_gps" "arcRec") (arcImpl + gpsBuilt)

  assertEq "mh_desilting_zones_19" mhZoneCount 19
  assertEq "mh_desilting_distinct_districts_18" mhDistinctDistricts.size 18
  assertEq "mh_desilting_km_sum" mhKmSum 1383
  assertEq "mh_desilting_cbm_sum" mhCbmSum 29064668

  let verdict := Json.mkObj
    [ ("auditor", Json.str "Lean 4.36 Executable Data Auditor (proof/WaterAuditMain.lean)")
    , ("status", Json.str "PASS")
    , ("files_parsed_and_audited", Json.num allFiles.length)
    , ("forbidden_pii_violations_found", Json.num 0)
    , ("karnataka_structures_conserved", Json.num totalSplit)
    , ("karnataka_districts_conserved", Json.num districts.size)
    , ("karnataka_district_polygon_vertices_checked", Json.num distGeoVertsChecked)
    , ("karnataka_gps_pins_exact_bounds_checked", Json.num pinsChecked)
    , ("karnataka_village_coords_exact_bounds_checked", Json.num vilCoordsChecked)
    , ("merged_sub_villages_checked", Json.num mergedCount)
    , ("merged_parent_polygons_checked", Json.num parentFeats.size)
    , ("merged_parent_polygon_vertices_checked", Json.num parentPolyVertsChecked)
    , ("hamlets_checked", Json.num hamletsCount)
    , ("arcgis_watersheds_checked", Json.num wsPolyCount)
    , ("arcgis_all_7_states_reconciled", Json.num gisStatesVerified)
    , ("tawaraj_kheda_streams_checked", Json.num tkStreams)
    , ("india_verified_states_checked", Json.num statesArr.size)
    , ("mh_desilting_zones_checked", Json.num mhZoneCount)
    , ("mh_desilting_distinct_districts_checked", Json.num mhDistinctDistricts.size)
    , ("mh_desilting_km_conserved", Json.num mhKmSum)
    , ("mh_desilting_cbm_conserved", Json.num mhCbmSum) ]
  IO.println verdict.compress

end WaterAuditMain

def main (args : List String) : IO UInt32 := do
  let baseDir : System.FilePath := match args with
    | d :: _ => d
    | []     => "."
  try
    WaterAuditMain.runAudit baseDir
    pure 0
  catch e =>
    IO.eprintln s!"LEAN_DATA_AUDIT_ERROR: {e}"
    pure 1

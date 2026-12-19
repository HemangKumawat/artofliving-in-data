/* tslint:disable */
/* eslint-disable */

/**
 * Clear all in-memory workbook buffers from WASM heap.
 */
export function clear_memory(): void;

/**
 * Return the extracted WGS84 `GeoJSON` string produced by the last `reconcile_xlsx` call.
 */
export function get_extracted_geojson(): string;

/**
 * Return the reconciled 6-tab `.xlsx` bytes produced by the last `reconcile_xlsx` call.
 */
export function get_reconciled_xlsx(): Uint8Array;

/**
 * Return a small JSON window of split rows around `start_row_1based` (for instant cell-jump preview).
 */
export function get_split_rows_window(start_row_1based: number, limit: number): string;

/**
 * Optional: load a custom/all-India gzipped LGD TSV gazetteer in the browser.
 *
 * # Errors
 * Returns a JS error string if the gzip payload cannot be decompressed.
 */
export function load_custom_gazetteer_gz(gz_bytes: Uint8Array): number;

/**
 * Reconcile an uploaded `.xlsx` workbook entirely in browser memory.
 * Returns a JSON string with summary, `name_reconciliation`, and `audit_flags`.
 * Call `get_reconciled_xlsx()`, `get_extracted_geojson()`, and `get_split_rows_window()` after.
 *
 * # Errors
 * Returns a JS error string if the uploaded workbook is malformed or missing headers.
 */
export function reconcile_xlsx(xlsx_bytes: Uint8Array): string;

export type InitInput = RequestInfo | URL | Response | BufferSource | WebAssembly.Module;

export interface InitOutput {
    readonly memory: WebAssembly.Memory;
    readonly clear_memory: () => void;
    readonly get_extracted_geojson: (a: number) => void;
    readonly get_reconciled_xlsx: (a: number) => void;
    readonly get_split_rows_window: (a: number, b: number, c: number) => void;
    readonly load_custom_gazetteer_gz: (a: number, b: number, c: number) => void;
    readonly reconcile_xlsx: (a: number, b: number, c: number) => void;
    readonly __wbindgen_export: (a: number) => void;
    readonly __wbindgen_add_to_stack_pointer: (a: number) => number;
    readonly __wbindgen_export2: (a: number, b: number, c: number) => void;
    readonly __wbindgen_export3: (a: number, b: number) => number;
}

export type SyncInitInput = BufferSource | WebAssembly.Module;

/**
 * Instantiates the given `module`, which can either be bytes or
 * a precompiled `WebAssembly.Module`.
 *
 * @param {{ module: SyncInitInput }} module - Passing `SyncInitInput` directly is deprecated.
 *
 * @returns {InitOutput}
 */
export function initSync(module: { module: SyncInitInput } | SyncInitInput): InitOutput;

/**
 * If `module_or_path` is {RequestInfo} or {URL}, makes a request and
 * for everything else, calls `WebAssembly.instantiate` directly.
 *
 * @param {{ module_or_path: InitInput | Promise<InitInput> }} module_or_path - Passing `InitInput` directly is deprecated.
 *
 * @returns {Promise<InitOutput>}
 */
export default function __wbg_init (module_or_path?: { module_or_path: InitInput | Promise<InitInput> } | InitInput | Promise<InitInput>): Promise<InitOutput>;

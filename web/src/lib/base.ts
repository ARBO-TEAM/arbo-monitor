/** The path the app is served under: empty when ARBO serves it, `/arbo/demo` in the online
 * demo. web/build.ts sets it at build time from ARBO_BASE. */
export const BASE: string = process.env["ARBO_BASE"] ?? "";

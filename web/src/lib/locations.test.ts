import { expect, test } from "bun:test";
import { clampQuorum, fresh, lastSeen, probeCommand, probeState, setupCommands } from "@/lib/locations";

test("the probe command keeps the token in a variable", () => {
  expect(probeCommand("https://arbo.example.com", "al_abc")).toBe(
    "export ARBO_PROBE_TOKEN='al_abc'\n./arbo probe --server https://arbo.example.com",
  );
});

test("a probe silent for two minutes reads as stale", () => {
  expect(lastSeen(null, 100)).toEqual({ text: "Never", stale: true });
  expect(lastSeen(100, 130)).toEqual({ text: "Just now", stale: false });
  expect(lastSeen(100, 219)).toEqual({ text: "1m ago", stale: false });
  expect(lastSeen(100, 220)).toEqual({ text: "2m ago", stale: true });
  expect(lastSeen(0, 3 * 86_400)).toEqual({ text: "3d ago", stale: true });
});

test("the quorum stays between 1 and the number of places", () => {
  expect(clampQuorum("3", 2)).toBe("2");
  expect(clampQuorum("0", 3)).toBe("1");
  expect(clampQuorum("2", 3)).toBe("2");
  expect(clampQuorum("", 3)).toBe("");
});

test("a place's result counts for two intervals and 30 seconds", () => {
  expect(fresh(1000 - 150, 1000, 60)).toBe(true);
  expect(fresh(1000 - 151, 1000, 60)).toBe(false);
});

test("the setup commands carry the server and the token", () => {
  const c = setupCommands("https://arbo.example.com", "al_abc");
  expect(c.docker).toContain("-e ARBO_PROBE_TOKEN='al_abc'");
  expect(c.docker.endsWith(" probe")).toBe(true);
  expect(c.linux).toContain("sudo ARBO_PROBE_TOKEN='al_abc' arbo probe install --server https://arbo.example.com");
  expect(c.once).toBe(probeCommand("https://arbo.example.com", "al_abc"));
});

test("a probe reads as running until it is silent for two minutes", () => {
  expect(probeState(100, 130)).toEqual({ running: true, label: "Running" });
  expect(probeState(null, 130)).toEqual({ running: false, label: "Not running yet" });
  expect(probeState(0, 6 * 3600)).toEqual({ running: false, label: "Not running, last seen 6h ago" });
});

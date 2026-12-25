/**
 * Measures ARBO and Monita on the same work: 500 HTTP checks every 60 seconds against
 * one nginx, each tool alone in Docker. Method and limits follow docs/monita/docs/guide/benchmark.md.
 *
 *   bun scripts/benchmark/run.ts [--only arbo,monita] [--warm 120] [--measure 180]
 *
 * Writes target/benchmark/<tool>.json and removes containers, volumes, and network afterwards.
 * Checks are counted from nginx's own access log so no tool reports on itself.
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";

const { values: arg } = parseArgs({
  options: {
    only: { type: "string", default: "arbo,monita" },
    warm: { type: "string", default: "120" },
    measure: { type: "string", default: "180" },
    image: { type: "string", default: "arbo:local" },
  },
});

const WARM = Number(arg.warm);
const MEASURE = Number(arg.measure);
const MONITORS = 500;
const STARTS = 5;
const OUT = join(resolve(import.meta.dir, "../.."), "target/benchmark");
const NET = "arbo-bench";
const TARGET = "bench-target";
const TOOL = "bench-tool";
const DATA = "bench-data";

async function docker(args: string[], stdin = ""): Promise<string> {
  const p = Bun.spawn(["docker", ...args], {
    stdin: new Blob([stdin]),
    stdout: "pipe",
    stderr: "pipe",
  });
  const [out, err, code] = await Promise.all([
    new Response(p.stdout).text(),
    new Response(p.stderr).text(),
    p.exited,
  ]);
  if (code !== 0) {
    throw new Error(`docker ${args.slice(0, 4).join(" ")} exited ${code}: ${err.trim() || out.trim()}`);
  }
  return out.trim();
}

const quiet = (args: string[]): Promise<string> => docker(args).catch(() => "");
const inTarget = (script: string): Promise<string> => docker(["exec", "-i", TARGET, "sh"], script);
const median = (n: number[]): number => [...n].sort((a, b) => a - b)[Math.floor(n.length / 2)]!;

type Tool = {
  name: string;
  image: string;
  local?: boolean;
  port: number;
  health: string;
  run: string[];
  setUp: () => Promise<void>;
};

const start = (t: Tool): Promise<string> =>
  docker(["run", "-d", "--name", TOOL, "--network", NET, "-v", `${DATA}:${t.run[0]}`, ...t.run.slice(1), t.image]);

const waitUp = (t: Tool): Promise<string> =>
  inTarget(`until curl -sfL -m 2 -o /dev/null http://${TOOL}:${t.port}${t.health}; do sleep 0.2; done`);

async function seedFiveHundred(t: Tool, email: string, password: string): Promise<void> {
  await inTarget(`
    set -e; B=http://${TOOL}:${t.port}; J=/tmp/jar; rm -f $J
    send() { curl -sf -b $J -c $J -H "Origin: $B" -H 'content-type: application/json' "$@"; }
    send -d '{"email":"${email}","password":"${password}"}' $B/api/ui/login
    for p in 1 2 3 4 5; do
      slug=$(send -d "{\\"name\\":\\"Bench $p\\",\\"homepage_url\\":\\"https://example.com\\"}" $B/api/ui/projects | sed 's/.*"slug":"\\([^"]*\\)".*/\\1/')
      for n in $(seq $(( (p - 1) * 100 + 1 )) $(( p * 100 ))); do
        send -o /dev/null -d "{\\"name\\":\\"check $n\\",\\"kind\\":\\"http\\",\\"url\\":\\"http://${TARGET}/m/$n\\",\\"interval_s\\":\\"60\\",\\"timeout_s\\":\\"10\\",\\"expected_status\\":\\"2xx\\",\\"severity\\":\\"warning\\",\\"is_public\\":false,\\"method\\":\\"GET\\"}" $B/api/ui/projects/$slug/monitors
      done
    done`);
}

const TOOLS: Record<string, Tool> = {
  arbo: {
    name: "ARBO",
    image: arg.image ?? "arbo:local",
    local: true,
    port: 7466,
    health: "/healthz",
    run: [
      "/data",
      "-e",
      "ARBO_ENV=dev",
      "-e",
      `ARBO_BASE_URL=http://${TOOL}:7466`,
      "-e",
      "ARBO_BIND=0.0.0.0:7466",
      "-e",
      "ARBO_DB_PATH=/data/arbo.db",
    ],
    async setUp() {
      const [email, password] = ["bench@example.com", "benchmark-password"];
      await docker(
        ["run", "--rm", "-i", "-v", `${DATA}:/data`, "-e", "ARBO_ENV=dev", "-e", "ARBO_DB_PATH=/data/arbo.db", this.image, "admin", "create", "--email", email],
        `${password}\n`,
      );
      await start(this);
      await waitUp(this);
      await seedFiveHundred(this, email, password);
    },
  },
  monita: {
    name: "Monita",
    image: "ghcr.io/pt-perkasa-pilar-utama/monita:1.4.1",
    port: 7466,
    health: "/healthz",
    run: ["/data", "-e", "MONITA_ENV=dev", "-e", `MONITA_BASE_URL=http://${TOOL}:7466`],
    async setUp() {
      const [email, password] = ["bench@example.com", "benchmark-password"];
      await docker(
        ["run", "--rm", "-i", "-v", `${DATA}:/data`, "-e", "MONITA_ENV=dev", this.image, "admin", "create", "--email", email],
        `${password}\n`,
      );
      await start(this);
      await waitUp(this);
      await seedFiveHundred(this, email, password);
    },
  },
};

async function clean(): Promise<void> {
  for (const c of [TOOL, TARGET]) await quiet(["rm", "-f", c]);
  await quiet(["volume", "rm", DATA]);
  await quiet(["network", "rm", NET]);
}

const MIB = 1024 * 1024;
const bytes = (s: string): number => {
  const m = /([\d.]+)\s*([KMG]?i?B)/.exec(s);
  if (!m) throw new Error(`not a size: ${s}`);
  const mult: Record<string, number> = { B: 1, KiB: 1024, MiB: MIB, GiB: 1024 * MIB, kB: 1e3, KB: 1e3, MB: 1e6, GB: 1e9 };
  return Number(m[1]) * mult[m[2]!]!;
};

async function startSeconds(t: Tool): Promise<number> {
  await docker(["stop", TOOL]);
  const answered = inTarget(
    `until curl -sfL -m 1 -o /dev/null http://${TOOL}:${t.port}${t.health}; do usleep 5000; done; curl -s -o /dev/null http://127.0.0.1/answered; sleep 0.1; grep ' /answered ' /tmp/checks.log | tail -1`,
  );
  await Bun.sleep(300);
  await docker(["start", TOOL]);
  const at = Number((await answered).split(" ")[0]);
  return at - Date.parse(await docker(["inspect", "-f", "{{.State.StartedAt}}", TOOL])) / 1000;
}

async function unpackedBytes(image: string): Promise<number> {
  const id = await docker(["create", image]);
  try {
    const p = Bun.spawn(["docker", "export", id], { stdout: "pipe" });
    let n = 0;
    for await (const chunk of p.stdout) n += chunk.length;
    return n;
  } finally {
    await docker(["rm", id]);
  }
}

async function measure(key: string): Promise<void> {
  const t = TOOLS[key];
  if (!t) throw new Error(`unknown tool: ${key}`);
  console.log(`${t.name}: ${t.image}`);
  await clean();
  if (!t.local) {
    await docker(["pull", "-q", t.image]);
  }
  const unpacked = await unpackedBytes(t.image);
  const imageSize = Number(await docker(["image", "inspect", "-f", "{{.Size}}", t.image]));
  await docker(["network", "create", NET]);
  await docker(["volume", "create", DATA]);
  await docker(["run", "-d", "--name", TARGET, "--network", NET, "nginx:1.29-alpine"]);
  await inTarget(`cat > /etc/nginx/conf.d/default.conf <<'C'
log_format bench '$msec $uri $status';
server { listen 80; access_log /tmp/checks.log bench; location / { return 200 'ok'; } }
C
nginx -s reload`);
  await t.setUp();
  await waitUp(t);
  console.log(`  ${MONITORS} checks added, warming up for ${WARM} s`);
  await Bun.sleep(WARM * 1000);

  const now = async (): Promise<number> => Number(await inTarget("date -u +%s"));
  const from = await now();
  const mem: number[] = [];
  const cpu: number[] = [];
  const rss: number[] = [];
  while ((await now()) - from < MEASURE) {
    const [c, m] = (await docker(["stats", "--no-stream", "--format", "{{.CPUPerc}};{{.MemUsage}}", TOOL])).split(";");
    cpu.push(Number.parseFloat(c!));
    mem.push(bytes(m!.split("/")[0]!) / MIB);
    const topOut = await quiet(["top", TOOL, "-eo", "pid,rss"]);
    if (topOut) {
      const topLines = topOut.split("\n").slice(1);
      rss.push(topLines.reduce((sum, l) => sum + Number(l.trim().split(/\s+/)[1] || 0), 0) / 1024);
    }
    await Bun.sleep(10_000);
  }
  const to = from + Math.floor(MEASURE / 60) * 60;
  const log = await inTarget(
    `awk '$1 >= ${from} && $1 < ${to} && $2 ~ /^\\/m\\// { n++; if ($3 != 200) bad++; if (!seen[$2]++) urls++ } END { print n + 0, urls + 0, bad + 0 }' /tmp/checks.log`,
  );
  const [checks, urls, bad] = log.split(" ").map(Number) as [number, number, number];

  const starts: number[] = [];
  for (let i = 0; i < STARTS; i++) starts.push(await startSeconds(t));
  const result = {
    tool: t.name,
    image: t.image,
    measured_at: new Date().toISOString(),
    warm_seconds: WARM,
    measure_seconds: MEASURE,
    seconds_counted: to - from,
    memory_mib: { median: Number(median(mem).toFixed(2)), max: Number(Math.max(...mem).toFixed(2)), samples: mem.length },
    rss_mib: rss.length ? { median: Number(median(rss).toFixed(2)), max: Number(Math.max(...rss).toFixed(2)) } : null,
    cpu_percent_of_a_core: {
      mean: Number((cpu.reduce((a, b) => a + b, 0) / cpu.length).toFixed(2)),
      median: Number(median(cpu).toFixed(2)),
    },
    checks_per_minute: Number(((checks / Math.max(1, to - from)) * 60).toFixed(1)),
    urls_checked: urls,
    failed: bad,
    start_seconds: { median: Number(median(starts).toFixed(3)), all: starts.map((s) => Number(s.toFixed(3))) },
    image_size_bytes: imageSize,
    image_unpacked_bytes: unpacked,
  };
  mkdirSync(OUT, { recursive: true });
  writeFileSync(join(OUT, `${key}.json`), `${JSON.stringify(result, null, 2)}\n`);
  console.log(JSON.stringify(result, null, 2));
}

try {
  for (const key of (arg.only ?? "arbo,monita").split(",").map((s) => s.trim()).filter(Boolean)) {
    await measure(key);
  }
} finally {
  await clean();
}

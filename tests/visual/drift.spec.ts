import { mkdirSync, writeFileSync } from "node:fs";
import { expect, test } from "@playwright/test";

type PreviewWindow = Window & { __preview?: { status: string; log: string[] } };

// Medium (180 s) at ?speed=60 is a 3 s loop, and ?freeze=T snaps the
// drift animation to T seconds into it. Phase 0 is the wrap at T=3 (freeze=0 means unfrozen),
// phases 1..3 are the +x extreme, the centre and the -x extreme of the sine path.
const LOOP_SECONDS = 3;
const PHASES: readonly number[] = [0, 1, 2, 3].map((k) => (k === 0 ? LOOP_SECONDS : (k * LOOP_SECONDS) / 4));

// scene.json backgroundColor 0x0B2F55: visible only where no layer's art covers the view.
const BACKGROUND: readonly number[] = [0x0b, 0x2f, 0x55];

interface EdgeStats {
  leftBackground: number;
  rightBackground: number;
  height: number;
}

async function frozenFrame(page: import("@playwright/test").Page, freeze: number, detail = "normal"): Promise<Buffer> {
  await page.goto(`/?detail=${detail}&speed=60&seed=7&freeze=${freeze}`);
  await page.waitForFunction(
    () => ["frozen", "error"].includes((window as PreviewWindow).__preview?.status ?? ""),
    null,
    { timeout: 90_000 },
  );
  const preview = await page.evaluate(() => (window as PreviewWindow).__preview);
  expect(preview?.status, preview?.log.join("\n")).toBe("frozen");
  // Let two consecutive captures agree so the frozen frame has been presented.
  await page.waitForTimeout(300);
  return page.locator("#display").screenshot();
}

// Counts exact scene-background pixels at the sides. At the wider sweep, real
// backdrop pixels can be a few shades from the background; they are still covered.
async function edgeStats(page: import("@playwright/test").Page, png: Buffer): Promise<EdgeStats> {
  return page.evaluate(
    async ({ b64, bg }) => {
      const img = new Image();
      img.src = `data:image/png;base64,${b64}`;
      await img.decode();
      const c = document.createElement("canvas");
      c.width = img.width;
      c.height = img.height;
      const ctx = c.getContext("2d") as CanvasRenderingContext2D;
      ctx.drawImage(img, 0, 0);
      const near = (d: Uint8ClampedArray, i: number): boolean =>
        d[i] === bg[0] && d[i + 1] === bg[1] && d[i + 2] === bg[2];
      const count = (x: number): number => {
        const d = ctx.getImageData(x, 0, 1, img.height).data;
        let n = 0;
        for (let y = 0; y < img.height; y++) if (near(d, y * 4)) n++;
        return n;
      };
      return { leftBackground: count(0), rightBackground: count(img.width - 1), height: img.height };
    },
    { b64: png.toString("base64"), bg: [...BACKGROUND] },
  );
}

// Bubbles, seaweed and fish run on their own clocks, so drift is compared only in the surface
// water band (above every fish lane), skipping columns within 120 px of a bubble source and
// the light-shaft columns (P3.4 day and moon shafts breathe and shimmer on their own clocks,
// so their opacity differs between freeze times; the 8 px margin covers the width wobble).
const BAND = { top: 0, bottom: 120 };
const BUBBLE_SOURCES_X: readonly number[] = [1176, 1590];
const SHAFT_SPANS: readonly (readonly [number, number])[] = [
  [264, 448],
  [1064, 448],
  [424, 448],
  [1204, 448],
];

async function bandMaxDiff(page: import("@playwright/test").Page, a: Buffer, b: Buffer): Promise<number> {
  return page.evaluate(
    async ({ a64, b64, band, sources, shafts }) => {
      const load = async (s: string): Promise<Uint8ClampedArray> => {
        const img = new Image();
        img.src = `data:image/png;base64,${s}`;
        await img.decode();
        const c = document.createElement("canvas");
        c.width = img.width;
        c.height = img.height;
        const ctx = c.getContext("2d") as CanvasRenderingContext2D;
        ctx.drawImage(img, 0, 0);
        return ctx.getImageData(0, band.top, img.width, band.bottom - band.top).data;
      };
      const [da, db] = [await load(a64), await load(b64)];
      const width = da.length / 4 / (band.bottom - band.top);
      let max = 0;
      for (let i = 0; i < da.length; i += 4) {
        const x = (i / 4) % width;
        if (sources.some((s) => Math.abs(x - s) < 120)) continue;
        if (shafts.some(([sx, sw]) => x >= sx - 8 && x < sx + sw + 8)) continue;
        for (let ch = 0; ch < 3; ch++) max = Math.max(max, Math.abs(da[i + ch] - db[i + ch]));
      }
      return max;
    },
    {
      a64: a.toString("base64"),
      b64: b.toString("base64"),
      band: BAND,
      sources: [...BUBBLE_SOURCES_X],
      shafts: SHAFT_SPANS.map((s) => [...s]),
    },
  );
}

test("camera drift never reveals the backdrop edge at four loop phases", async ({ page }) => {
  // Four page loads, each building the full fish population before the freeze.
  test.setTimeout(400_000);
  const frames: Buffer[] = [];
  for (const [k, freeze] of PHASES.entries()) {
    const png = await frozenFrame(page, freeze);
    frames.push(png);
    if (process.env.DRIFT_SAVE) {
      mkdirSync(process.env.DRIFT_SAVE, { recursive: true });
      writeFileSync(`${process.env.DRIFT_SAVE}/drift-phase-${k}.png`, png);
    }
    const stats = await edgeStats(page, png);
    expect(stats.leftBackground, `phase ${k} (freeze=${freeze}) left edge shows background`).toBe(0);
    expect(stats.rightBackground, `phase ${k} (freeze=${freeze}) right edge shows background`).toBe(0);
  }
  // The drift really moves, and the loop closes: the wrap (phase 0) and the centre (phase 2)
  // are both zero offset.
  expect(await bandMaxDiff(page, frames[1], frames[3]), "+x and -x extremes should differ").toBeGreaterThan(8);
  expect(await bandMaxDiff(page, frames[2], frames[1]), "centre and +x extreme should differ").toBeGreaterThan(8);
  expect(await bandMaxDiff(page, frames[0], frames[2]), "phase 0 (wrap) and the centre should both be zero offset").toBeLessThanOrEqual(2);
});

test("Low covers the screen and pans its continuous plate", async ({ page }) => {
  test.setTimeout(210_000);
  const renderer = await page.evaluate(() => {
    const gl = document.createElement("canvas").getContext("webgl");
    const ext = gl?.getExtension("WEBGL_debug_renderer_info");
    return ext ? String(gl?.getParameter(ext.UNMASKED_RENDERER_WEBGL)) : "unknown";
  });
  console.log(`Low pan renderer: ${renderer}`);
  if (process.env.PW_GPU !== "swiftshader") expect(renderer).toContain("Metal");
  const endpoints: Buffer[] = [];
  for (const phase of [PHASES[1], PHASES[3]]) {
    const frame = await frozenFrame(page, phase, "low");
    endpoints.push(frame);
    const stats = await edgeStats(page, frame);
    expect(stats.leftBackground, "Low has no exposed left edge").toBe(0);
    expect(stats.rightBackground, "Low has no exposed right edge").toBe(0);
  }
  expect(await bandMaxDiff(page, endpoints[0], endpoints[1]), "Low moves its backdrop").toBeGreaterThan(8);
});

// Unlike frozen frames, this exercises live animation bindings. Speed18 also
// aliases a five-second watchdog interval, so recovery must be disabled here.
test("live drift moves without false recovery in accelerated preview", async ({ page }) => {
  test.setTimeout(120_000);
  await page.goto("/?speed=18&seed=7&night=day");
  await page.waitForFunction(
    () => (window as PreviewWindow).__preview?.log.some((line) => line.includes("REEFTANK ready")),
    null,
    { timeout: 90_000 },
  );
  const frames: Buffer[] = [];
  for (let i = 0; i < 4; i++) {
    await page.waitForTimeout(1300);
    frames.push(await page.locator("#display").screenshot());
  }
  const diffs = await Promise.all(frames.slice(1).map((f) => bandMaxDiff(page, frames[0], f)));
  expect(Math.max(...diffs), "live backdrop motion, without freeze shim").toBeGreaterThan(2);
  await page.waitForTimeout(16000);
  const log = await page.evaluate(() => (window as PreviewWindow).__preview?.log ?? []);
  expect(log.some((line) => line.includes("DRIFT recovering"))).toBe(false);
});

// Exercise actual live SG transform bindings instead of the freeze-time seek shim.
for (const detail of ["normal", "potato", "low"]) {
  test(`live layer transforms pan together at different depths (${detail})`, async ({ page }) => {
    await page.goto(`/?detail=${detail}&speed=6&seed=7&night=0&driftProbe=1`);
    const read = () => page.evaluate(() =>
      ((window as PreviewWindow).__preview?.log ?? []).flatMap((line) => {
        const match = /PREVIEW_DRIFT (\[[^\]]+\])/.exec(line);
        return match ? [JSON.parse(match[1]) as [number, number, number]] : [];
      }),
    );
    // Populated first loads can spend several seconds building the SG graph.
    // Wait for actual travel, not a machine-dependent number of tick messages.
    await expect.poll(async () => {
      const xs = (await read()).map(([back]) => back);
      return xs.length > 8 ? Math.max(...xs) - Math.min(...xs) : 0;
    }, { timeout: 30_000 }).toBeGreaterThan(35).catch(async (error) => {
      const recent = await page.evaluate(() => (window as PreviewWindow).__preview?.log.slice(-30));
      throw new Error(String(error) + "\n" + JSON.stringify(recent));
    });
    const offsets = await read();
    const spread = (i: number) => {
      const xs = offsets.map((o) => o[i]);
      return Math.max(...xs) - Math.min(...xs);
    };
    expect(spread(0), "backdrop is live, not fixed behind the sand").toBeGreaterThan(35);
    expect(spread(1), "mid layer moves farther than backdrop").toBeGreaterThan(spread(0));
    expect(spread(2), "foreground has the largest traversal range").toBeGreaterThan(spread(1));
    const substantial = offsets.filter(([, , front]) => Math.abs(front) > 25);
    expect(substantial.length).toBeGreaterThan(3);
    for (const [back, mid, front] of substantial) {
      expect(back).toBeCloseTo(front * (detail === "low" ? 0.8 : 0.5), 1);
      expect(mid).toBeCloseTo(front * (detail === "low" ? 0.852 : 0.63), 1);
    }
  });
}

test("Camera drift cycles and applies each saved speed without changing the sweep", async ({ page }) => {
  test.setTimeout(150_000);
  const settingsUrl = "/?scene=ReefTankSettings&lifeProbe=1";
  const read = <T>(prefix: string) => page.evaluate((tag) => {
    const line = (window as PreviewWindow).__preview?.log.findLast((item) => item.includes(tag));
    return line ? JSON.parse(line.slice(line.indexOf(tag) + tag.length)) as T : null;
  }, prefix);
  const menu = () => read<{ focus: number; rows: string[] }>("PREVIEW_LIFE_MENU ");
  const label = (value: string) =>
    expect.poll(async () => (await menu())?.rows[3], { timeout: 20_000 }).toBe(`Camera drift: ${value}`);
  const setup = async (duration: number, running: boolean) => {
    await page.goto("/?detail=potato&driftProbe=1&seed=7&night=day");
    await expect.poll(() => read("PREVIEW_DRIFT_SETUP "), { timeout: 25_000 }).toEqual({ duration, running });
  };
  const select = async () => {
    await expect.poll(async () => (await menu())?.focus).toBe(0);
    for (let row = 1; row <= 3; row++) {
      await page.keyboard.press("ArrowDown");
      await expect.poll(async () => (await menu())?.focus).toBe(row);
    }
    await page.keyboard.press("Enter");
  };
  await page.goto(settingsUrl);
  await label("Medium");
  await setup(180, true);
  for (const [value, next, seconds, running] of [
    ["Medium", "Fast", 90, true],
    ["Fast", "Off", 90, false],
    ["Off", "Slow", 720, true],
    ["Slow", "Medium", 180, true],
  ] as const) {
    await page.goto(settingsUrl);
    await label(value);
    await select();
    await label(next);
    await setup(seconds, running);
  }
});

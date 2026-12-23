import { readFileSync } from "node:fs";
import { expect, test } from "@playwright/test";

type PreviewWindow = Window & { __preview?: { status: string; log: string[] } };

async function frozen(page: import("@playwright/test").Page, query: string): Promise<void> {
  await page.goto(`/?seed=7&freeze=3&${query}`);
  await page.waitForFunction(
    () => ["frozen", "error"].includes((window as PreviewWindow).__preview?.status ?? ""),
    null, { timeout: 90_000 },
  );
  const preview = await page.evaluate(() => (window as PreviewWindow).__preview);
  expect(preview?.status, preview?.log.join("\n")).toBe("frozen");
  expect(preview?.log.filter((line) => /error,|Runtime Error|Type Mismatch/i.test(line))).toEqual([]);
}

// The canvas can still be painting when the preview reports "frozen", so a frame kept as a
// reference is taken only once two captures half a second apart match.
async function settledFrame(page: import("@playwright/test").Page): Promise<Buffer> {
  let frame = await page.locator("#display").screenshot();
  await expect.poll(async () => {
    const previous = frame;
    await page.waitForTimeout(500);
    frame = await page.locator("#display").screenshot();
    return frame.equals(previous);
  }, { timeout: 15_000 }).toBe(true);
  return frame;
}

// Separate loads of one frozen URL differ by a few levels on a few hundred animated-edge
// pixels, so two frames are compared with the screenshot baselines' tolerance, not byte for byte.
async function changedPixels(page: import("@playwright/test").Page, a: Buffer, b: Buffer): Promise<number> {
  return page.evaluate(async ({ x, y }) => {
    const decode = async (b64: string): Promise<Uint8ClampedArray> => {
      const img = new Image();
      img.src = `data:image/png;base64,${b64}`;
      await img.decode();
      const c = document.createElement("canvas");
      c.width = img.width;
      c.height = img.height;
      const ctx = c.getContext("2d") as CanvasRenderingContext2D;
      ctx.drawImage(img, 0, 0);
      return ctx.getImageData(0, 0, img.width, img.height).data;
    };
    const [p, q] = await Promise.all([decode(x), decode(y)]);
    let n = 0;
    for (let i = 0; i < p.length; i += 4) {
      if (Math.max(Math.abs(p[i] - q[i]), Math.abs(p[i + 1] - q[i + 1]), Math.abs(p[i + 2] - q[i + 2])) > 8) n++;
    }
    return n;
  }, { x: a.toString("base64"), y: b.toString("base64") });
}

for (const [name, time] of [["day", "2026-11-04T13:05"], ["night", "2026-11-04T23:05"]]) {
  test(`subtle background clock ${name}`, async ({ page }) => {
    await frozen(page, `clock=1&time=${time}`);
    await expect(page.locator("#display")).toHaveScreenshot(`clock-${name}.png`);
    const enabledFrame = await page.locator("#display").screenshot();
    await frozen(page, `clock=0&time=${time}`);
    expect((await page.locator("#display").screenshot()).equals(enabledFrame)).toBe(false);
  });
}

test("clock defaults off and leaves the tank unchanged", async ({ page }) => {
  await frozen(page, "time=2026-11-04T13:05");
  const defaultFrame = await settledFrame(page);
  await frozen(page, "clock=0&time=2026-11-04T13:05");
  // The suite's maxDiffPixelRatio (0.001) on a 1920x1080 frame.
  await expect.poll(async () =>
    (await changedPixels(page, defaultFrame, await page.locator("#display").screenshot())) / (1920 * 1080))
    .toBeLessThan(0.001);
});

test("clock is behind fish and keeps independent drift with camera off", () => {
  const source = readFileSync("components/ReefTank/ReefTank.brs", "utf8");
  expect(source).toContain('findNode("waterGradient")');
  expect(source).toContain('water.createChild("BackgroundClock")');
  const config = JSON.parse(readFileSync("config/scene.json", "utf8"));
  const layers = config.layers.map((layer: { id: string }) => layer.id);
  expect(layers.indexOf("waterGradient")).toBeLessThan(layers.indexOf("backLane"));
  const clock = readFileSync("components/BackgroundClock/BackgroundClock.brs", "utf8");
  expect(clock).not.toContain("m.top.drift");
  const layout = readFileSync("components/BackgroundClock/BackgroundClock.xml", "utf8");
  expect(layout).toContain('translation="[606.9,140]" scale="[1.1,1.1]"');
  expect(clock).toContain('m.tick.control = "stop"');
  expect(clock).toContain('m.drift.control = "stop"');
});

// The preview stays at 1080p internally; this checks its 720px presentation fit,
// not native Roku 720p output or TV viewing-distance readability.
test("clock fits a 720p-sized viewport", async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 720 });
  await frozen(page, "clock=1&time=2026-11-04T23:05");
  await expect(page.locator("#display")).toHaveScreenshot("clock-night-720-viewport.png");
});

for (const [name, time] of [["midnight", "00:00"], ["noon", "12:00"], ["late-night", "23:59"]]) {
  test(`explicit 24-hour clock ${name}`, async ({ page }) => {
    await frozen(page, `clock=1&clockFormat=24h&time=2026-11-04T${time}`);
    await expect(page.locator("#display")).toHaveScreenshot(`clock-24h-${name}.png`);
  });
}

test("Clock shimmer persists, animates only when both settings are on, and defaults off", async ({ page }) => {
  test.setTimeout(125_000);
  const menuUrl = "/?scene=ReefTankSettings&lifeProbe=1";
  const probes = <T>(tag: string) => page.evaluate((prefix) =>
    ((window as PreviewWindow).__preview?.log ?? []).flatMap((line) =>
      line.includes(prefix) ? [JSON.parse(line.slice(line.indexOf(prefix) + prefix.length)) as T] : []), tag);
  const menu = async () => (await probes<{focus: number; rows: string[]}>("PREVIEW_LIFE_MENU ")).at(-1);
  const label = (value: string) =>
    expect.poll(async () => (await menu())?.rows[6], { timeout: 20_000 }).toBe(`Clock shimmer: ${value}`);
  const shimmer = () => probes<{visible: boolean; created: boolean; scale: [number, number]}>("PREVIEW_CLOCK_SHIMMER ");
  const tank = (clock: 0 | 1) => page.goto(`/?detail=potato&seed=7&clock=${clock}&clockProbe=1&night=day&time=13:05`);
  const select = async () => {
    await expect.poll(async () => (await menu())?.focus).toBe(0);
    for (let row = 1; row <= 6; row++) {
      await page.keyboard.press("ArrowDown");
      await expect.poll(async () => (await menu())?.focus).toBe(row);
    }
    await page.keyboard.press("Enter");
  };

  await page.goto(menuUrl);
  await label("Off");
  const clockRows = (await menu())?.rows.slice(5, 8);
  expect(clockRows).toEqual(["Background clock: Off", "Clock shimmer: Off", "Clock format: Device setting"]);
  await tank(1);
  await expect.poll(async () => (await shimmer()).at(-1), { timeout: 20_000 })
    .toEqual({ visible: true, created: false, scale: [expect.closeTo(1.1), expect.closeTo(1.1)] });

  await page.goto(menuUrl);
  await label("Off");
  await select();
  await label("On");
  await tank(1);
  await expect.poll(async () => {
    const samples = (await shimmer()).filter((sample) => sample.visible && sample.created);
    const xs = samples.map((sample) => sample.scale[0]);
    return xs.length >= 2 ? Math.max(...xs) - Math.min(...xs) : 0;
  }, { timeout: 20_000 }).toBeGreaterThan(0.028);

  await tank(0);
  await expect.poll(async () => (await shimmer()).at(-1), { timeout: 20_000 })
    .toEqual({ visible: false, created: false, scale: [expect.closeTo(1.1), expect.closeTo(1.1)] });

  await page.goto(menuUrl);
  await label("On");
  await select();
  await label("Off");
  await tank(1);
  await expect.poll(async () => (await shimmer()).at(-1), { timeout: 20_000 })
    .toEqual({ visible: true, created: false, scale: [expect.closeTo(1.1), expect.closeTo(1.1)] });
});

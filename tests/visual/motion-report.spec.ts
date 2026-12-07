import { expect, test } from "@playwright/test";

type Probe = { focus: number; rows: string[]; dialog?: string; buttons?: string[]; messages?: string[] };
type Preview = Window & { __preview?: { log: string[] } };

for (const fixture of ["ready", "malformed", "timing"]) {
  test(`Motion Report opens, arms, and cancels (${fixture})`, async ({ page }) => {
    const read = () => page.evaluate(() => {
      const prefix = "PREVIEW_LIFE_MENU ";
      const line = (window as Preview).__preview?.log.findLast((item) => item.includes(prefix));
      return line ? JSON.parse(line.substring(line.indexOf(prefix) + prefix.length)) as Probe : null;
    });
    const dialog = () => expect.poll(async () => (await read())?.dialog);
    const buttons = () => expect.poll(async () => (await read())?.buttons);
    const messages = () => expect.poll(async () => (await read())?.messages?.join("\n"));
    await page.goto(`/?scene=ReefTankSettings&lifeProbe=1&motionReportFixture=${fixture}`);
    await expect.poll(async () => (await read())?.rows[10]).toBe("Motion Report");
    for (let row = 1; row <= 10; row++) {
      await page.keyboard.press("ArrowDown");
      await expect.poll(async () => (await read())?.focus).toBe(row);
    }
    await page.keyboard.press("Enter");
    await dialog().toBe("Motion Report");
    await buttons().toContain("Record next run");
    if (fixture === "ready") {
      await messages().toContain("Gaps of 50 ms or more: 4");
      await page.keyboard.press("ArrowDown");
      await page.keyboard.press("Enter");
      await dialog().toBe("Recorded settings");
      await messages().toContain("Fish motion: Gentle");
      await page.keyboard.press("Enter");
      await messages().toContain("God rays: Off");
      await page.keyboard.press("Enter");
      await messages().toContain("Fish school: Small");
      await page.keyboard.press("Enter");
      await dialog().toBe("Motion Report");
    } else if (fixture === "timing") {
      await page.keyboard.press("ArrowDown");
      await page.keyboard.press("Enter");
      await dialog().toBe("Timing details");
      await messages().toContain("Gap pairs about 1–2 seconds apart: 2 of 3");
      await messages().toContain("Largest gap: 89 ms; Fish update overlapped by 31 ms");
      await page.keyboard.press("Enter");
      await messages().toContain("Fish update: max 31 ms, total 80 ms, 220 calls");
      await page.keyboard.press("Enter");
      await dialog().toBe("Motion Report");
    } else {
      await messages().toContain("No completed motion report yet.");
    }
    await page.keyboard.press("Enter");
    await buttons().toContain("Cancel recording");
    await messages().toContain("Armed for the next run.");
    await page.keyboard.press("Enter");
    await messages().toContain("Recording canceled.");
    await buttons().toContain("Record next run");
    await page.keyboard.press("Escape");
    await dialog().toBeUndefined();
    await expect.poll(async () => (await read())?.focus).toBe(10);
    const errors = await page.evaluate(() => (window as Preview).__preview?.log.filter((line) => /Runtime Error|Type Mismatch/i.test(line)));
    expect(errors).toEqual([]);
  });
}

test("Motion Report samples the simulated native launch once and shuts down", async ({ page }) => {
  const read = () => page.evaluate(() => {
    const prefix = "PREVIEW_MOTION_CAPTURE ";
    const line = (window as Preview).__preview?.log.findLast((item) => item.includes(prefix));
    return line ? JSON.parse(line.substring(line.indexOf(prefix) + prefix.length)) : null;
  });
  await page.goto("/?detail=normal&motionReportFixture=record&lifeFixture=%7B%22fishSchool%22%3A%22small%22%2C%22fishPopulation%22%3A%22fewer%22%7D&seed=7");
  await expect.poll(read, { timeout: 15_000 }).toMatchObject({
    launch: "render-ready", armed: false, sampling: true,
  });
  await expect.poll(read, { timeout: 38_000 }).toMatchObject({
    armed: false, sampling: false,
    report: {
      schema: 2,
      options: { detail: "normal" },
      trace: { spans: { "Fish update": { count: expect.any(Number) }, "School update": { count: expect.any(Number) } }, handoffs: { Fish: { count: expect.any(Number) }, School: { count: expect.any(Number) } } },
      durationMs: expect.any(Number),
      intervals: expect.any(Number),
    },
  });
  const { report } = await read();
  expect(report.durationMs).toBeGreaterThanOrEqual(29_500);
  expect(report.intervals).toBeGreaterThan(10);
  const consoleReports = await page.evaluate(() => {
    const prefix = "REEFTANK_MOTION_REPORT ";
    return (window as Preview).__preview?.log.filter((line) => line.includes(prefix))
      .map((line) => JSON.parse(line.substring(line.indexOf(prefix) + prefix.length)));
  });
  expect(consoleReports).toEqual([report]);
});

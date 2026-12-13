import { expect, test, type Page } from "@playwright/test";

type ProbeWindow = Window & { __preview?: { status: string; log: string[] } };
type Menu = { menu: boolean; focus: number; rows: string[]; hint: string };
function probe<T>(page: Page, tag: string): Promise<T | null> {
  return page.evaluate((prefix) => {
    const line = (window as ProbeWindow).__preview?.log.findLast((item) => item.includes(prefix));
    return line ? JSON.parse(line.substring(line.indexOf(prefix) + prefix.length)) : null;
  }, tag);
}

async function openTankLife(page: Page) {
  const menu = () => probe<Menu>(page, "PREVIEW_LIFE_MENU ");
  // A loaded host can take several seconds to boot the preview, longer than the 5 s a poll waits.
  await page.waitForFunction(
    () => (window as ProbeWindow).__preview?.log.some((item) => item.includes("PREVIEW_LIFE_MENU ")) ?? false,
    null,
    { timeout: 30_000 },
  );
  const focus = (row: number) => expect.poll(async () => (await menu())?.focus).toBe(row);
  const label = (row: number, title: string) => expect.poll(async () => (await menu())?.rows[row]).toBe(title);
  async function downFrom(start: number, end: number) {
    for (let i = start + 1; i <= end; i++) {
      await page.keyboard.press("ArrowDown");
      await focus(i);
    }
  }
  const select = () => page.keyboard.press("Enter");
  await focus(0);
  await label(2, "Tank Life");
  await downFrom(0, 2);
  await select();
  await expect.poll(async () => (await menu())?.rows).toEqual([
    "Fish", "Critters", "Plants & coral", "Water & lighting", "Back to settings",
  ]);
  await focus(0);
  return { menu, label, focus, downFrom, select };
}

test("Tank Life groups settings and persists individual overrides", async ({ page }) => {
  await page.goto("/?scene=ReefTankSettings&lifeProbe=1");
  const { menu, focus, label, downFrom, select } = await openTankLife(page);
  await expect.poll(async () => (await menu())?.hint).toBe(
    "Mix fish and critters. Open each category to choose what goes in your tank.",
  );
  await select();
  await expect.poll(async () => (await menu())?.rows).toEqual([
    "Fish population: Auto", "Fish motion: Auto", "Fish turning: Off", "Fish school: Auto",
    "Arch swimmer: Auto", "Lionfish: Auto", "Back to Tank Life",
  ]);
  await focus(0);
  await expect.poll(async () => (await menu())?.hint).toBe(
    "Auto follows Detail. Changes apply at next launch.",
  );
  await select();
  await label(0, "Fish population: Fewer");
  await downFrom(0, 1);
  await select();
  await label(1, "Fish motion: Gentle");
  await downFrom(1, 2);
  await select();
  await label(2, "Fish turning: On");
  await downFrom(2, 3);
  await select();
  await label(3, "Fish school: On");
  await select();
  await label(3, "Fish school: Small");
  await downFrom(3, 4);
  await expect.poll(async () => (await menu())?.hint).toBe(
    "A small, dim fish that now and then swims through the little rock arch in the backdrop.",
  );
  await downFrom(4, 5);
  await select();
  await label(5, "Lionfish: On");
  await select();
  await label(5, "Lionfish: Off");
  await downFrom(5, 6);
  await select();
  await label(0, "Fish");
  await focus(0);

  await downFrom(0, 1);
  await select();
  await expect.poll(async () => (await menu())?.rows).toEqual([
    "Shrimp: Auto", "Crab: Auto", "Anemone: Auto", "Starfish: Auto", "Back to Tank Life",
  ]);
  await focus(0);
  await downFrom(0, 4);
  await select();
  await label(1, "Critters");
  await focus(1);

  await downFrom(1, 2);
  await select();
  await expect.poll(async () => (await menu())?.rows).toEqual([
    "Seaweed: Auto", "Layered coral: Auto", "Back to Tank Life",
  ]);
  await focus(0);
  await downFrom(0, 2);
  await select();
  await label(2, "Plants & coral");
  await focus(2);

  await downFrom(2, 3);
  await select();
  await expect.poll(async () => (await menu())?.rows).toEqual([
    "Bubbles: Auto", "Glow: Auto", "Caustics: Auto", "God rays: Auto", "Back to Tank Life",
  ]);
  await focus(0);
  await select();
  await label(0, "Bubbles: On");
  await select();
  await label(0, "Bubbles: Off");
  await downFrom(0, 4);
  await select();
  await label(3, "Water & lighting");
  await focus(3);
  await downFrom(3, 4);
  await select();
  await expect.poll(async () => (await menu())?.menu).toBe(false);
  await focus(2);

  await page.reload();
  await openTankLife(page);
  await select();
  await label(0, "Fish population: Fewer");
  await label(1, "Fish motion: Gentle");
  await label(2, "Fish turning: On");
  await label(3, "Fish school: Small");
  await label(5, "Lionfish: Off");
  await downFrom(0, 6);
  await select();
  await label(0, "Fish");
  await downFrom(0, 3);
  await select();
  await label(0, "Bubbles: Off");
});

test("Low Glow can cycle while other lights stay unavailable", async ({ page }) => {
  await page.goto("/?scene=ReefTankSettings&lifeProbe=1&lifeFixture=" +
    encodeURIComponent(JSON.stringify({ detailProfile: "low", caustics: "on", godRays: "on" })));
  const { downFrom, focus, label, select } = await openTankLife(page);
  await downFrom(0, 3);
  await select();
  await label(1, "Glow: Auto");
  await focus(0);
  await downFrom(0, 1);
  for (const value of ["On", "Off", "Auto"]) {
    await select();
    await label(1, "Glow: " + value);
  }
  for (const [row, name] of [[2, "Caustics"], [3, "God rays"]] as const) {
    await downFrom(row - 1, row);
    await select();
    await label(row, name + ": Unavailable in this Detail preset");
  }
});

for (const [detail, profile, expected] of [
  ["normal", { bubbles: "off", shrimp: "off", glow: "off" }, { bubbles: 0, seaweed: 4, shrimp: 0, crab: 1, emission: 0, schools: 1 }],
  ["low", { bubbles: "on", seaweed: "off", shrimp: "on", crab: "off", glow: "auto" }, { bubbles: 12, seaweed: 0, shrimp: 1, crab: 0, emission: 0, schools: 0 }],
  ["potato", { bubbles: "on", seaweed: "on", shrimp: "on", crab: "on", glow: "on" }, { bubbles: 0, seaweed: 0, shrimp: 0, crab: 0, emission: 0, schools: 0 }],
] as const) {
  test(`Tank Life allocates only requested supported features at night (${detail})`, async ({ page }) => {
    await page.goto(`/?detail=${detail}&night=1&seed=7&freeze=1&lifeProbe=1&lifeFixture=` +
      encodeURIComponent(JSON.stringify(profile)));
    await expect.poll(() => probe(page, "PREVIEW_LIFE "), { timeout: 30_000 }).toMatchObject(expected);
  });
}

test("Low Glow On lights only painted coral behind the fish", async ({ page }) => {
  await page.goto("/?detail=low&night=1&seed=7&freeze=1&lifeProbe=1&lifeFixture=" +
    encodeURIComponent(JSON.stringify({ glow: "on" })));
  const life = () => probe<{ emission: number }>(page, "PREVIEW_LIFE ");
  await expect.poll(async () => (await life())?.emission ?? 0, { timeout: 30_000 }).toBeGreaterThan(0);
  await expect.poll(life).toMatchObject({ backdropglow: 15, othercoralglow: 0, schools: 0, layeredcoral: 0, caustics: 0, dayrays: 0, moonrays: 0 });
});

test("The crown covers animated tentacle roots and the complete anemone draws in front of passing fish", async ({ page }) => {
  await page.goto("/?detail=normal&night=0&seed=7&lifeProbe=1&lifeFixture=" +
    encodeURIComponent(JSON.stringify({ anemone: "on" })));
  await expect.poll(() => probe(page, "PREVIEW_LIFE "), { timeout: 30_000 }).toMatchObject({
    anemone: 1,
    anemonebodywithtentacles: true,
    anemonecrownoverroots: true,
    anemonetentacles: 7,
    anemoneaheadoffish: true,
  });
});

test("Normal glow lights the layered coral, or the painted reef without it", async ({ page }) => {
  for (const layeredCoral of ["off", "on"]) {
    await page.goto("/?detail=normal&night=1&seed=7&freeze=1&lifeProbe=1&lifeFixture=" +
      encodeURIComponent(JSON.stringify({ glow: "on", layeredCoral })));
    const life = () => probe<{ backdropglow: number; othercoralglow: number }>(page, "PREVIEW_LIFE ");
    const expected = layeredCoral === "off" ? { backdropglow: 15, othercoralglow: 0 } : { backdropglow: 0 };
    await expect.poll(life, { timeout: 30_000 }).toMatchObject(expected);
    const count = (await life())!.othercoralglow;
    if (layeredCoral === "on") expect(count).toBeGreaterThan(0);
    else expect(count).toBe(0);
  }
});

for (const [name, detail, night, flags, expected] of [
  ["default lights", "normal", 0, {}, { caustics: 1, dayrays: 2, moonrays: 2 }],
  ["caustics off", "normal", 0, { caustics: "off" }, { caustics: 0, dayrays: 2, moonrays: 2 }],
  ["rays off", "high", 1, { godRays: "off" }, { caustics: 1, dayrays: 0, moonrays: 0 }],
  ["Low enforces its light budget", "low", 0, { caustics: "on", godRays: "on" }, { caustics: 0, dayrays: 0, moonrays: 0 }],
  ["Potato enforces its light budget", "potato", 1, { caustics: "on", godRays: "on" }, { caustics: 0, dayrays: 0, moonrays: 0 }],
] as const) {
  test(`Tank Life lighting: ${name}`, async ({ page }) => {
    await page.goto(`/?detail=${detail}&night=${night}&seed=7&freeze=1&lifeProbe=1&lifeFixture=` +
      encodeURIComponent(JSON.stringify(flags)));
    await expect.poll(() => probe(page, "PREVIEW_LIFE "), { timeout: 30_000 }).toMatchObject(expected);
  });
}


const lifeOff = Object.fromEntries([
  "bubbles", "seaweed", "shrimp", "crab", "glow", "caustics", "godRays",
  "fishSchool", "layeredCoral", "archSwimmer", "anemone", "starfish",
].map((key) => [key, "off"]));
const noScenery = { schools: 0, layeredcoral: 0, archswimmer: 0, anemone: 0, starfish: 0 };
const otherLifeOff = { bubbles: 0, seaweed: 0, shrimp: 0, crab: 0, emission: 0, caustics: 0, dayrays: 0, moonrays: 0 };

for (const [option, expected] of [
  ["", {}],
  ["fishSchool", { schools: 1 }],
  ["layeredCoral", { layeredcoral: 22 }],
  ["archSwimmer", { archswimmer: 1 }],
  ["anemone", { anemone: 0 }],
  ["starfish", { starfish: 1 }],
] as const) {
  test(`Normal Tank Life isolates ${option || "all off"}`, async ({ page }) => {
    const flags = { ...lifeOff, ...(option ? { [option]: "on" } : {}) };
    await page.goto("/?detail=normal&night=0&seed=7&freeze=1&lifeProbe=1&lifeFixture=" +
      encodeURIComponent(JSON.stringify(flags)));
    await expect.poll(() => probe(page, "PREVIEW_LIFE "), { timeout: 30_000 }).toMatchObject({
      ...noScenery, ...otherLifeOff, ...expected, fish: 8 + (option === "fishSchool" ? 6 : option === "archSwimmer" ? 2 : 0),
    });
  });
}

test("The anemone is built when Layered coral is on", async ({ page }) => {
  const flags = { ...lifeOff, anemone: "on", layeredCoral: "on" };
  await page.goto("/?detail=normal&night=0&seed=7&freeze=1&lifeProbe=1&lifeFixture=" +
    encodeURIComponent(JSON.stringify(flags)));
  await expect.poll(() => probe(page, "PREVIEW_LIFE "), { timeout: 30_000 }).toMatchObject({ anemone: 1, layeredcoral: 22 });
});

for (const [detail, lionfish, expected] of [
  ["normal", "auto", { fish: 8, lionfish: 1 }],
  ["normal", "off", { fish: 7, lionfish: 0 }],
  ["high", "off", { fish: 14, lionfish: 0 }],
  ["low", "on", { fish: 6, lionfish: 1 }],
  ["potato", "on", { fish: 3, lionfish: 0 }],
] as const) {
  test(`Lionfish ${lionfish} in ${detail}`, async ({ page }) => {
    const flags = { ...lifeOff, lionfish };
    await page.goto(`/?detail=${detail}&night=0&seed=7&freeze=1&lifeProbe=1&lifeFixture=` +
      encodeURIComponent(JSON.stringify(flags)));
    await expect.poll(() => probe(page, "PREVIEW_LIFE "), { timeout: 30_000 }).toMatchObject(expected);
  });
}

test("Small School and Fewer Fish preserve Normal scenery and a lionfish", async ({ page }) => {
  const flags = { ...lifeOff, fishSchool: "small", fishPopulation: "fewer", fishMotion: "gentle", layeredCoral: "on" };
  await page.goto("/?detail=normal&night=0&seed=7&freeze=1&lifeProbe=1&lifeFixture=" +
    encodeURIComponent(JSON.stringify(flags)));
  await expect.poll(() => probe(page, "PREVIEW_LIFE "), { timeout: 30_000 }).toMatchObject({
    schools: 1, layeredcoral: 22, fish: 8, lionfish: 1,
  });
});

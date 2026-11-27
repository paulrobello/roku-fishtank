import { expect, test, type Page } from "@playwright/test";

type ProbeWindow = Window & { __preview?: { status: string; log: string[] } };
type Menu = { menu: boolean; focus: number; rows: string[] };
function probe<T>(page: Page, tag: string): Promise<T | null> {
  return page.evaluate((prefix) => {
    const line = (window as ProbeWindow).__preview?.log.findLast((item) => item.includes(prefix));
    return line ? JSON.parse(line.substring(line.indexOf(prefix) + prefix.length)) : null;
  }, tag);
}

test("Tank Life cycles and persists overrides without leaving the native list", async ({ page }) => {
  await page.goto("/?scene=ReefTankSettings&lifeProbe=1");
  const menu = () => probe<Menu>(page, "PREVIEW_LIFE_MENU ");
  async function focus(row: number) {
    await expect.poll(async () => (await menu())?.focus).toBe(row);
  }
  async function label(row: number, title: string) {
    await expect.poll(async () => (await menu())?.rows[row]).toBe(title);
  }
  async function open() {
    await focus(0);
    await label(1, "Detail: Normal");
    await label(2, "Tank Life");
    for (let i = 1; i <= 2; i++) {
      await page.keyboard.press("ArrowDown");
      await focus(i);
    }
    await page.keyboard.press("Enter");
    await label(0, "Bubbles: Auto");
  }
  await open();
  await page.keyboard.press("Enter");
  await label(0, "Bubbles: On");
  await page.keyboard.press("Enter");
  await label(0, "Bubbles: Off");
  await expect.poll(async () => (await menu())?.rows[1]).toBe("Seaweed: Auto");

  for (let i = 1; i <= 16; i++) {
    await page.keyboard.press("ArrowDown");
    await focus(i);
    if (i === 7) {
      await label(i, "Fish school: Auto");
      await page.keyboard.press("Enter");
      await label(i, "Fish school: On");
      await page.keyboard.press("Enter");
      await label(i, "Fish school: Small");
    }
    if (i === 12) await label(i, "Starfish: Auto");
    if (i === 13) {
      await label(i, "Lionfish: Auto");
      await page.keyboard.press("Enter");
      await label(i, "Lionfish: On");
      await page.keyboard.press("Enter");
      await label(i, "Lionfish: Off");
    }
    if (i === 14 || i === 15) {
      const name = i === 14 ? "Fish population" : "Fish motion";
      await label(i, name + ": Auto");
      await page.keyboard.press("Enter");
      await label(i, name + (i === 14 ? ": Fewer" : ": Gentle"));
    }
    if (i === 5 || i === 6) {
      const name = i === 5 ? "Caustics" : "God rays";
      await label(i, name + ": Auto");
      await page.keyboard.press("Enter");
      await label(i, name + ": On");
      await page.keyboard.press("Enter");
      await label(i, name + ": Off");
    }
  }
  await page.keyboard.press("Enter");
  await expect.poll(async () => (await menu())?.menu).toBe(false);
  await focus(2);

  await page.reload();
  await focus(0);
  for (let i = 1; i <= 2; i++) {
    await page.keyboard.press("ArrowDown");
    await focus(i);
  }
  await page.keyboard.press("Enter");
  await label(0, "Bubbles: Off");
  await label(5, "Caustics: Off");
  await label(6, "God rays: Off");
  await label(7, "Fish school: Small");
  await label(13, "Lionfish: Off");
  await label(14, "Fish population: Fewer");
  await label(15, "Fish motion: Gentle");
});

test("Low Glow can cycle while other lights stay unavailable", async ({ page }) => {
  await page.goto("/?scene=ReefTankSettings&lifeProbe=1&lifeFixture=" +
    encodeURIComponent(JSON.stringify({ detailProfile: "low", caustics: "on", godRays: "on" })));
  const menu = () => probe<Menu>(page, "PREVIEW_LIFE_MENU ");
  await expect.poll(async () => (await menu())?.focus).toBe(0);
  for (let i = 1; i <= 2; i++) {
    await page.keyboard.press("ArrowDown");
    await expect.poll(async () => (await menu())?.focus).toBe(i);
  }
  await page.keyboard.press("Enter");
  await expect.poll(async () => (await menu())?.rows[4]).toBe("Glow: Auto");
  for (let i = 1; i <= 4; i++) {
    await page.keyboard.press("ArrowDown");
    await expect.poll(async () => (await menu())?.focus).toBe(i);
  }
  for (const value of ["On", "Off", "Auto"]) {
    await page.keyboard.press("Enter");
    await expect.poll(async () => (await menu())?.rows[4]).toBe("Glow: " + value);
  }
  for (const [row, name] of [[5, "Caustics"], [6, "God rays"]] as const) {
    await expect.poll(async () => (await menu())?.rows[row]).toBe(name + ": Unavailable in this Detail preset");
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
  await expect.poll(life).toMatchObject({ backdropglow: 1, othercoralglow: 0, schools: 0, layeredCoral: 0, caustics: 0, dayrays: 0, moonrays: 0 });
});

test("Normal only builds coral glow for present decorations", async ({ page }) => {
  for (const layeredCoral of ["off", "on"]) {
    await page.goto("/?detail=normal&night=1&seed=7&freeze=1&lifeProbe=1&lifeFixture=" +
      encodeURIComponent(JSON.stringify({ glow: "on", layeredCoral })));
    const life = () => probe<{ othercoralglow: number }>(page, "PREVIEW_LIFE ");
    await expect.poll(life, { timeout: 30_000 }).toMatchObject({ backdropglow: 0 });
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
  "fishSchool", "layeredCoral", "archSwimmer", "anemone", "ripples", "starfish",
].map((key) => [key, "off"]));
const noScenery = { schools: 0, layeredCoral: 0, archSwimmer: 0, anemone: 0, ripples: 0, starfish: 0 };
const otherLifeOff = { bubbles: 0, seaweed: 0, shrimp: 0, crab: 0, emission: 0, caustics: 0, dayrays: 0, moonrays: 0 };

for (const [option, expected] of [
  ["", {}],
  ["fishSchool", { schools: 1 }],
  ["layeredCoral", { layeredCoral: 22 }],
  ["archSwimmer", { archSwimmer: 1 }],
  ["anemone", { anemone: 1 }],
  ["ripples", { ripples: 1 }],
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

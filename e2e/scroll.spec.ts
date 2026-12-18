import { test, expect, type Page } from "@playwright/test";
test.setTimeout(120000);
// Raw touch events instead of Input.synthesizeScrollGesture, which never scrolled on the Linux CI runner
const swipe = async (page: Page) => {
  const c = await page.context().newCDPSession(page);
  await page.evaluate(() => {
    const w = window as unknown as { touchMoves: number };
    w.touchMoves = 0;
    window.addEventListener("touchmove", () => w.touchMoves++, { capture: true, passive: true });
  });
  for (let i = 0; i < 3; i++) {
    await c.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: 200, y: 600 }] });
    for (let y = 575; y >= 100; y -= 25) {
      await c.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: 200, y }] });
      await page.waitForTimeout(16);
    }
    await c.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  }
  await page.waitForTimeout(1000);
  return page.evaluate(() => ({
    y: scrollY,
    h: document.documentElement.scrollHeight,
    bodyOv: getComputedStyle(document.body).overflowY,
    touchMoves: (window as unknown as { touchMoves: number }).touchMoves,
  }));
};
for (const missing of [false, true]) {
  test(`mobile scroll (initialFX ${missing ? "missing" : "ok"})`, async ({ page }, info) => {
    test.skip(info.project.name !== "mobile");
    if (missing) await page.route(/initialFX-.*\.js/, (r) => r.fulfill({ status: 404, body: "" }));
    let loads = 0; page.on("load", () => loads++);
    await page.goto("/");
    await page.waitForTimeout(4000);
    const r = await swipe(page);
    console.log(`MOBILE missing=${missing}`, JSON.stringify(r), "loads", loads);
    expect(r.y).toBeGreaterThan(100);
  });
}
test("tablet 900px scroll", async ({ browser }) => {
  const ctx = await browser.newContext({ viewport: { width: 900, height: 1200 }, hasTouch: true });
  const page = await ctx.newPage();
  await page.goto("http://localhost:4173/");
  await page.waitForTimeout(4000);
  const r = await swipe(page);
  console.log("TABLET", JSON.stringify(r)); expect(r.y).toBeGreaterThan(100);
  await ctx.close();
});

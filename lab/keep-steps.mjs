// Diagnostic only: takes this checkout's own installed-app journey and keeps
// the steps up to a window's join by its pasted link, with the machine's
// protection read once joined.
import { readFileSync, writeFileSync } from "node:fs";

const source = "tests/windows/installed-windows.spec.ts";
let text = readFileSync(source, "utf8").replaceAll("\r\n", "\n");
const replaceOnce = (from, to) => {
  const parts = text.split(from);
  if (parts.length !== 2) throw new Error(`${parts.length - 1} places for: ${from}`);
  text = parts.join(to);
};
const steps = text.match(/^ {2}await test\.step\(/gm)?.length ?? 0;
if (steps < 10) throw new Error(`only ${steps} steps found`);
text = text.replace(/^ {2}await test\.step\(/gm, "  await labStep(");
replaceOnce(
  'test("the Windows installer installs for this person',
  `const LAB_KEPT = [
  /^it installed for this person alone/,
  /^it opened after install the way/,
  /^with no Git on the PC/,
  /^the window joins a home by its pasted link/,
];
const labMarks: string[] = [];
function labMark(text: string) {
  labMarks.push(new Date().toISOString() + " " + text);
  keep("lab-marks.txt", labMarks.join("\\n") + "\\n");
}
async function labStep(title: string, body: () => unknown) {
  if (!LAB_KEPT.some((kept) => kept.test(title))) return;
  labMark("start: " + title.slice(0, 90));
  try {
    await test.step(title, body as () => Promise<void>);
    labMark("done: " + title.slice(0, 90));
  } catch (error) {
    labMark("failed: " + title.slice(0, 90) + " " + String(error).slice(0, 400));
    throw error;
  }
  if (!title.startsWith("with no Git on the PC")) return;
  // The first window opened with no Git found; the next launch opens it anew.
  for (const { pid } of topAppProcesses()) {
    try {
      execFileSync("taskkill", ["/PID", String(pid), "/T", "/F"], { stdio: "ignore" });
    } catch {}
  }
  await expect.poll(() => topAppProcesses().length, { timeout: 30_000 }).toBe(0);
}

test("the Windows installer installs for this person`,
);
replaceOnce(
  '      if (evidence) screenshot(join(evidence, "window-joined.png"));\n',
  `      if (evidence) screenshot(join(evidence, "window-joined.png"));
      labMark("joined: the work run reached the home and answered it");
      await new Promise((resolve) => setTimeout(resolve, 30_000));
      labMark("thirty seconds after the join, work runs: " + JSON.stringify(workRunProcesses()));
      labMark("the work's task: " + String(runTask(label)?.state));
      labMark("home still answered: " + String((await copyHello(home, device?.id ?? "").catch(() => null)) !== null));
      // With no address answering, the joined PC looks for its home on the network.
      labMark("start: the home stops answering");
      await home.close();
      home.close = async () => {};
      await new Promise((resolve) => setTimeout(resolve, 120_000));
      labMark("two minutes after the home stopped, work runs: " + JSON.stringify(workRunProcesses()));
      labMark("the work's task: " + String(runTask(label)?.state));
      if (evidence) screenshot(join(evidence, "two-minutes-after-home-stopped.png"));
      if (labMarks.length > 0) return;
`,
);
writeFileSync("tests/windows/lab-join.spec.ts", text);
console.log(`kept 4 of ${steps} steps`);

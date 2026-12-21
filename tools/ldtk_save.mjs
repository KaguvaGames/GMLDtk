// node tools/ldtk_save.mjs <LDtk.exe> <file.ldtk>...
// Opens each project in LDtk with a profile of its own, saves it and closes LDtk again. So LDtk itself works out the auto-layers,
// writes the level files and makes the pictures that the self-test compares with. Needs Node 22 or newer. Takes about half a minute for each.
import { spawn, execFileSync } from 'node:child_process'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path';
const [exe, ...files] = process.argv.slice(2), sleep = (n) => new Promise((r) => setTimeout(r, n));
async function save(file, port) {
    const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'gmldtk_'));
    // with these settings LDtk doesn't start with its news, which keep it from saving
    fs.mkdirSync(path.join(profile, 'settings')); fs.writeFileSync(path.join(profile, 'settings', 'settings.cfg'), JSON.stringify({ lastKnownVersion: '1.5.3-64bits' }));
    const p = spawn(exe, [path.resolve(file), `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`], { stdio: 'ignore' });
    let ws;
    try {
        const end = Date.now() + 60000; let page, id = 0; const wait = {}, before = fs.statSync(file).mtimeMs;
        while (!page) { if (Date.now() > end) throw new Error('LDtk did not start'); await sleep(500); try { page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((x) => x.url.includes('app.html')); } catch { } }
        ws = new WebSocket(page.webSocketDebuggerUrl); await new Promise((r) => (ws.onopen = r));
        ws.onmessage = (e) => { const m = JSON.parse(e.data); if (m.id) wait[m.id](m.result ?? m.error); else if (m.method === 'Runtime.exceptionThrown') console.log('LDtk stopped:', JSON.stringify(m.params.exceptionDetails.exception?.description ?? m.params).slice(0, 700)); }; ws.send(JSON.stringify({ id: 0, method: 'Runtime.enable' }));
        const js = (expression) => new Promise((r) => { wait[++id] = (m) => r(m.result?.value); ws.send(JSON.stringify({ id, method: 'Runtime.evaluate', params: { expression, returnByValue: true } })); });
        const press = async (what) => { while (!(await js(`(() => { const b = document.querySelector(${JSON.stringify(what)}); if (b) b.click(); return !!b; })()`))) { if (Date.now() > end) throw new Error('no button ' + what + '. LDtk says: ' + (await js('document.body.innerText'))?.slice(-900)); await sleep(500); } };
        await press('#mainPanel, button.editProject'); await sleep(5000); await press('button.editProject'); await sleep(1500);
        for (let i = 0; fs.statSync(file).mtimeMs === before; i++) { if (i % 20 === 0) await press('button.save'); if (Date.now() > end) throw new Error('not saved. LDtk says: ' + (await js('document.body.innerText'))?.slice(-900)); await sleep(500); }
        await sleep(5000); console.log('saved', file); return true;
    } catch (e) { console.log('FAILED', file, e.message); return false; }
    finally { try { ws?.close(); } catch { } try { process.platform === 'win32' ? execFileSync('taskkill', ['/T', '/F', '/PID', String(p.pid)], { stdio: 'ignore' }) : p.kill(); } catch { } for (let i = 0; i < 20; i++) { await sleep(500); try { fs.rmSync(profile, { recursive: true, force: true }); break; } catch { } } }
}
let ok = true; for (let i = 0; i < files.length; i++) ok = (await save(files[i], 9400 + (process.pid % 500))) && ok;
process.exit(ok ? 0 : 1);

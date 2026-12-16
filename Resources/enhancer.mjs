import { spawn, execFileSync } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { createInterface } from 'node:readline/promises';
import { setTimeout as delay } from 'node:timers/promises';
import { pathToFileURL } from 'node:url';

const executable = '/Applications/ChatGPT.app/Contents/MacOS/ChatGPT';
const appPage = 'app://-/index.html';
const cssURL = process.env.MODU_CSS_FILE;

// 仅保留在本进程中发起的请求，忽略所有协议事件和页面标题。
export function pipeClient(child) {
  let sequence = 0;
  let buffer = '';
  const pending = new Map();
  function close() {
    for (const request of pending.values()) request.reject(new Error('调试管道已关闭'));
    pending.clear();
  }
  child.on('exit', close);
  child.on('error', close);
  const [, , , input, output] = child.stdio;
  input.on('error', close);
  output.on('error', close);
  output.on('end', close);
  output.setEncoding('utf8');
  output.on('data', chunk => {
    buffer += chunk;
    let end;
    while ((end = buffer.indexOf('\0')) >= 0) {
      const message = JSON.parse(buffer.slice(0, end));
      buffer = buffer.slice(end + 1);
      const request = pending.get(message.id);
      if (!request) continue;
      pending.delete(message.id);
      if (message.error) request.reject(new Error('Codex 拒绝了调试请求'));
      else request.resolve(message.result);
    }
  });
  return async function call(method, params = {}, sessionId) {
    if (input.destroyed || !input.writable) throw new Error('调试管道不可用');
    const id = ++sequence;
    let timer;
    try {
      return await new Promise((resolve, reject) => {
        pending.set(id, { resolve, reject });
        timer = setTimeout(() => reject(new Error('请求超时')), 5000);
        input.write(JSON.stringify({ id, method, params, sessionId }) + '\0');
      });
    } finally {
      clearTimeout(timer);
      pending.delete(id);
    }
  };
}

// 此函数也在渲染进程中运行，只查询标记的数量，样式表仅属于当前文档。
export function applyStyle(mode, css) {
  if (location.protocol !== 'app:' || location.host !== '-') return null;
  if (document.readyState !== 'complete' && mode !== 'restore') return null;
  const key = Symbol.for('local.codex.markdown-enhancer.sheet.v1');
  const previous = document[key];
  if (mode === 'restore') {
    if (previous) document.adoptedStyleSheets = document.adoptedStyleSheets.filter(s => s !== previous);
    delete document[key];
  } else {
    const sheet = new CSSStyleSheet();
    sheet.replaceSync(css);
    if (!sheet.cssRules.length) throw new Error('样式表为空');
    document.adoptedStyleSheets = [...document.adoptedStyleSheets.filter(s => s !== previous), sheet];
    document[key] = sheet;
  }
  const roots = document.querySelectorAll('[data-markdown-text-style="assistant-message"]');
  return { roots: roots.length };
}

export async function update(call, mode) {
  const css = mode === 'restore' ? '' : await readFile(cssURL, 'utf8');
  const { targetInfos } = await call('Target.getTargets', { filter: [{ type: 'page' }] });
  const pages = targetInfos.filter(t => t.url.split(/[?#]/, 1)[0] === appPage);
  const counts = [];
  for (const page of pages) {
    const { sessionId } = await call('Target.attachToTarget', { targetId: page.targetId, flatten: true });
    try {
      const result = await call('Runtime.evaluate', {
        expression: '(' + applyStyle.toString() + ')(' + JSON.stringify(mode) + ',' + JSON.stringify(css) + ')',
        returnByValue: true
      }, sessionId);
      if (result.exceptionDetails) throw new Error('窗口未接受样式操作');
      if (Number.isInteger(result.result.value?.roots)) counts.push(result.result.value);
    } finally {
      await call('Target.detachFromTarget', { sessionId });
    }
  }
  return counts;
}

async function main() {
  if (process.argv.length !== 3 || process.argv[2] !== 'enable') {
    throw new Error('用法：node enhancer.mjs enable；启动后在同一终端输入 reload 或 restore');
  }
  // comm 只包含可执行文件路径，不取命令行参数。
  const processes = execFileSync('/bin/ps', ['-axo', 'comm='], { encoding: 'utf8' });
  if (processes.split('\n').some(p => p.trim() === executable)) {
    throw new Error('Codex 正在运行。请保存工作并在方便时自行退出，再运行 enable。');
  }
  const child = spawn(executable, ['--remote-debugging-pipe'], {
    detached: true, stdio: ['ignore', 'ignore', 'ignore', 'pipe', 'pipe']
  });
  const call = pipeClient(child);
  child.once('error', () => console.error('无法启动 /Applications/ChatGPT.app'));
  const terminal = createInterface({ input: process.stdin, output: process.stdout });
  child.once('close', () => terminal.close());
  const report = (mode, counts) => console.log(
    counts.length ? mode + ' 完成，窗口数 ' + counts.length + '，assistant 标记数 ' + counts.reduce((sum, item) => sum + item.roots, 0)
                  : '尚未找到主窗口。打开对话后输入 reload。'
  );
  console.log('请保持终端开启。输入 reload 重新应用，restore 移除；操作完成后可正常退出 Codex。');
  try {
    await call('Browser.getVersion');
    let counts = [];
    for (let attempt = 0; attempt < 30 && !counts.length; attempt++) {
      counts = await update(call, 'enable');
      if (!counts.length) await delay(300);
    }
    report('enable', counts);
    for await (const line of terminal) {
      const mode = line.trim();
      if (!['reload', 'restore', 'enable'].includes(mode)) { console.log('可用命令：enable、reload、restore'); continue; }
      try { report(mode, await update(call, mode)); }
      catch (error) { console.error(error.message + '；可重试当前命令。'); }
    }
  } finally {
    terminal.close();
  }
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch(error => { console.error(error.message); process.exitCode = 1; });
}

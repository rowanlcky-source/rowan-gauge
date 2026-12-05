const { chromium } = require('playwright-core');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname,'..');
const script = fs.readFileSync(path.join(root,'Resources/footer.js'),'utf8');
const css = fs.readFileSync(path.join(root,'Resources/footer.css'),'utf8');
const a = '00000000-1000-4000-8000-000000000001', b = a.replace(/1$/,'2');
const data = {model:'示例模型',provider:'示例服务商',usageUpdates:12,recentInputs:[18200,24800,26200,34700,36200,42100,51200,46400,51500,68900,72000,77400],activity:{messages:5,commands:18,searches:3,tools:4,compactions:1},capacity:200000, time:'2026-12-05T08:00:00Z',turn:{input:77400,cache:12140,output:2125,reasoning:240,total:79525},session:{input:362535,cache:75000,write:0,output:5670,reasoning:815,total:368205}};
(async()=>{
  const browser=await chromium.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true});
  try{
    for(const [width,theme,lang] of [[700,'light','zh-CN'],[300,'dark','zh-CN'],[700,'light','en-US'],[300,'dark','en-US']]){
      const en = lang === 'en-US';
      const page=await browser.newPage({locale: 'en-US',viewport:{width:width+32,height:1200}});
      await page.setContent(`<html lang="${lang}" style="color-scheme:${theme}"><style>*{box-sizing:border-box}body{margin:16px;font:15px system-ui;background:Canvas;color:CanvasText}footer{width:100%}.composer{border:1px solid #8885;border-radius:15px;padding:12px}.tools{display:flex;justify-content:space-between;margin-top:18px}button{color:inherit;background:transparent;border:0}small{font:12px system-ui;color:GrayText}</style><main data-app-shell-main-surface><div data-app-shell-focus-area="main"><footer data-thread-composer-backdrop><div data-above-composer-conversation-id="${a}"></div><div data-codex-composer-root><div class="composer"><div data-codex-composer contenteditable>继续对话…</div><div class="tools"><button>＋　自定义</button><button>发送 ↑</button></div></div></div></footer></div></main><small>用量栏预览 · 示例数据</small>`);
      await page.evaluate(script+'('+JSON.stringify(css)+')');
      const host=page.locator('[data-emerald-usage]'), summary=host.locator('summary');
      const update=(id,sample)=>page.evaluate(([id,sample])=>window.__emeraldUsage.update(id,sample),[id,sample]);
      await summary.focus();await summary.press('Enter');assert(await host.getByText(en?'Waiting for usage data for this chat':'等待本次对话的用量记录').isVisible());
      assert(await update(a,en?{...data,model:'Example model',provider:'Example provider'}:data));assert.equal(await host.locator('.remaining').innerText(),'60%');assert.equal(await host.locator('tbody tr').first().locator('td').first().innerText(),'79,525');
      assert.equal(await host.locator('tbody tr').first().locator('td').last().innerText(),'368,205');
      assert.equal(await host.locator('.available').innerText(), '120,475');
      assert.equal(await host.locator('.bars i').count(), 12);
      assert.equal(await host.locator('.change').innerText(),en?'Up 5.4K · Peak 77.4K':'较上次增加 5.4K · 峰值 77.4K');
      assert.equal(await host.locator('.activity-list > span').last().innerText(),en?'1 compaction':'1 上下文压缩');
      const writes = host.getByRole('row', {name:en?/Cache writes/:/缓存写入/}).locator('td');
      assert.equal(await writes.first().innerText(),'—'); assert.equal(await writes.last().innerText(),'0');
      assert.equal(await host.getByRole('row', {name:en?/Cache hit rate/:/缓存命中率/}).locator('td').last().innerText(),'20.7%');
      assert.equal(await host.locator('.updates').innerText(),en?'12 usage updates':'12 次用量更新');
      assert(!await page.evaluate(()=>document.querySelector('[data-codex-composer-root]').contains(document.querySelector('[data-emerald-usage]'))));
      assert((await summary.boundingBox()).y >= (await page.locator('.tools').boundingBox()).y + (await page.locator('.tools').boundingBox()).height);
      assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
      await summary.blur();
      await host.screenshot({path:path.join(root,'build',`preview-${theme}${en?'-en':''}.png`)});
      await summary.press('Escape');assert.equal(await host.locator('details').getAttribute('open'),null);
      for(const [key,text] of Object.entries({input:'362.5K', output:'5.7K', cache:'75K', room:'60%', memory:'20.7%', total:'368.2K'})) {
        const field=summary.locator(`.${key} b`);
        assert(await field.isVisible());assert.equal(await field.innerText(),text);
      }
      assert(await summary.evaluate(node=>node.scrollWidth<=node.clientWidth));
      await summary.blur();
      await page.mouse.move(0,0);
      assert.notEqual(await summary.evaluate(node=>getComputedStyle(node).backgroundColor),'rgba(0, 0, 0, 0)');
      const preview = `preview-collapsed${theme==='dark'?'-dark':''}${en?'-en':''}.png`;
      await host.screenshot({path:path.join(root,'build',preview)});
      for(const [total,capacity,expected] of [[1,200,'99%'],[160,100,'0%'],[0,200,'100%'],[null,200,'—'],[-1,200,'—'],[30,0,'—']]) {
        await update(a,{...data,capacity,turn:{...data.turn,total}});
        assert.equal(await summary.locator('.remaining').innerText(),expected);
      }
      await summary.press('Enter');
      await host.locator('select').selectOption(en?'zh':'en');
      assert.equal(await host.locator('.room [data-word]').textContent(),en?'上下文余量':'Context left');
      await host.locator('select').selectOption('auto');
      await page.evaluate(()=>{document.documentElement.lang='fr-FR';window.__emeraldUsage.inspect()});
      assert.equal(await host.locator('.room [data-word]').textContent(),'Context left');
      await page.locator('[data-codex-composer]').fill('草稿');await page.locator('[data-above-composer-conversation-id]').evaluate((n,id)=>n.dataset.aboveComposerConversationId=id,b);
      assert.equal(await update(a,data),false);assert.equal(await host.locator('.remaining').innerText(),'—');
      assert(await update(b,{...data,capacity:0}));assert.equal(await host.locator('.remaining').innerText(),'—');
      // A previous chat's portal may survive in the shared focus area before this footer.
      await page.evaluate(old=>{
        const node=document.createElement('div');node.dataset.aboveComposerConversationId=old;
        document.querySelector('[data-thread-composer-backdrop]').before(node);node.id='old-portal';
      },a);
      assert(await update(b,data));assert.equal(await update(a,data),false);
      await page.locator('[data-codex-composer]').evaluate((n,id)=>n.dataset.conversationId=id,a);
      assert.equal(await update(b,data),false);assert.equal(await host.count(),0);
      await page.locator('[data-codex-composer]').evaluate(n=>n.removeAttribute('data-conversation-id'));
      await page.locator('#old-portal').evaluate(n=>n.remove());
      await page.evaluate(()=>{document.querySelector('[data-above-composer-conversation-id]').remove();window.__emeraldUsage.inspect()});assert.equal(await host.count(),0);
      await page.evaluate(()=>window.__emeraldUsage.remove());assert.equal(await page.locator('[contenteditable]').innerText(),'草稿');await page.close();
    }
  }finally{await browser.close()}
  console.log('Light/dark, narrow width, keyboard, placement, unavailable usage, isolation and cleanup passed.');
})().catch(e=>{console.error(e);process.exitCode=1});

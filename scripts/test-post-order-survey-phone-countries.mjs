import assert from 'node:assert/strict'
import fs from 'node:fs'
import vm from 'node:vm'

// 受注後アンケートの電話番号の国番号リスト（Q3 当日の連絡先と Q9 日本国外の緊急連絡先）
const html = fs.readFileSync(new URL('../apps/forms-studio/public/post-order-survey/index.html', import.meta.url), 'utf8')
const line = (prefix) => {
  const found = html.split('\n').find((text) => text.startsWith(prefix))
  assert.ok(found, `${prefix} not found`)
  return found
}
const context = vm.createContext({})
vm.runInContext(
  [line('const COUNTRIES='), line('const COUNTRY='), line('const DIAL=')].join('\n') + '\nthis.lists=JSON.stringify({COUNTRIES,COUNTRY,DIAL})',
  context,
)
const {COUNTRIES, COUNTRY, DIAL} = JSON.parse(context.lists)

// Argentina +54 を国番号と居住国の両方で選べる
assert.deepEqual(DIAL.find((item) => item[2] === '+54 Argentina'), ['🇦🇷 Argentina +54', '🇦🇷 アルゼンチン +54', '+54 Argentina'])
assert.deepEqual(COUNTRY.find((item) => item[2] === 'Argentina'), ['🇦🇷 Argentina', '🇦🇷 アルゼンチン', 'Argentina'])

// リストにない国の人のために、国番号の最後に Other がある
assert.deepEqual(DIAL.at(-1), ['Other', 'その他', 'Other'])
assert.equal(DIAL.filter((item) => item[2] === 'Other').length, 1)

// 既存の国の選択肢は変えない（送信されるのは表示名で、FW は「国 + 番号」として読む）
assert.equal(DIAL.length, COUNTRIES.length + 1)
for (const [name, , code] of COUNTRIES) assert.ok(DIAL.some((item) => item[2] === `+${code} ${name}`), name)
assert.ok(DIAL.some((item) => item[2] === '+81 Japan'))
assert.equal(new Set(DIAL.map((item) => item[2])).size, DIAL.length)

// Q3 と Q9 の両方の「国」がこのリストを使う
const dialCells = html.match(/\["Country","国","select",DIAL,"half"\]/g) || []
assert.equal(dialCells.length, 2)
assert.ok(html.includes('j:"当日連絡がつく電話番号"'))
assert.ok(html.includes('j:"日本国外の緊急連絡先"'))
// Other を選んだ人に、番号欄へ国番号から書くよう案内する
assert.equal((html.match(/choose Other and type the full number with its country code/g) || []).length, 2)
assert.equal((html.match(/「その他」を選び、国番号から番号をすべて入力してください/g) || []).length, 2)

console.log('POST_ORDER_PHONE_COUNTRIES_OK argentina/other/q3-q9')

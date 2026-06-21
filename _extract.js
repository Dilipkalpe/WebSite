const fs = require('fs');
const path = 'C:\\Users\\PLC\\.cursor\\projects\\c-Users-PLC-Desktop-Web\\agent-transcripts\\83f76bee-3c88-4f2d-b810-78950f188f0a\\83f76bee-3c88-4f2d-b810-78950f188f0a.jsonl';
const lines = fs.readFileSync(path, 'utf8').split(/\r?\n/);
const d = JSON.parse(lines[59]);
for (const item of d.message.content) {
  if (item.name === 'Write') {
    fs.writeFileSync('C:\\Users\\PLC\\Desktop\\Web\\index_restore_base.html', item.input.contents);
    console.log('OK', item.input.contents.length);
  }
}

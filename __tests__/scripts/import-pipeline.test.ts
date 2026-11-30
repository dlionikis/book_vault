import { spawnSync } from 'child_process';
import path from 'path';

it('passes the file-transfer, metadata-recovery, retry, and cleanup safety suite', () => {
  const result = spawnSync(
    'python3',
    ['-B', '-m', 'unittest', 'discover', '-s', 'scripts/tests', '-v'],
    { cwd: path.resolve(__dirname, '../..'), encoding: 'utf8', timeout: 30_000 }
  );
  if (result.error || result.status !== 0) {
    throw new Error(`${result.error ?? ''}\n${result.stdout}\n${result.stderr}`);
  }
});

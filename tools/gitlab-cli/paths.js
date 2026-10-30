import path from 'path';
import os from 'os';

/**
 * Thư mục lưu data của tool trong AppData (không nằm trong project).
 * Windows: %LOCALAPPDATA%\ica-gd-gitlab-cli
 * macOS:   ~/Library/Application Support/ica-gd-gitlab-cli
 * Linux:   ~/.local/share/ica-gd-gitlab-cli
 */
function getAppDataRoot() {
  if (process.env.LOCALAPPDATA) {
    return process.env.LOCALAPPDATA;
  }
  if (process.platform === 'darwin') {
    return path.join(os.homedir(), 'Library', 'Application Support');
  }
  return path.join(os.homedir(), '.local', 'share');
}

export const dataDir = path.join(getAppDataRoot(), 'ica-gd-gitlab-cli');
export const cacheFile = path.join(dataDir, 'cache.json');
export const historyFile = path.join(dataDir, 'build_history.json');

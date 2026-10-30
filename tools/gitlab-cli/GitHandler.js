import { simpleGit } from 'simple-git';
import axios from 'axios';
import chalk from 'chalk';
import ora from 'ora';
import fs from 'fs-extra';
import path from 'path';
import dotenv from 'dotenv';
import { cacheFile } from './paths.js';

// Khớp BUILD_TYPE / ENVIRONMENT / BUILD_OS bên .gitlab-ci.yml
export const BUILD_TYPES = new Set(['apk', 'ipa', 'cdn']);
export const ENVIRONMENTS = new Set(['live', 'sandbox', 'dev']);
export const CDN_OS = ['android', 'ios'];
// Build folder nằm ở .build/<folder>/android|ios (tools/ci/import_js_build.py)
export const BUILD_ROOT = '.build';

// Các biến tùy chọn chỉ lấy từ .env: xóa dòng trong .env là lần trigger sau không gửi nữa.
export const OPTIONAL_ENV_KEYS = ['ENABLE_RELEASE_LOG'];

export function isTruthyEnv(value) {
  return ['1', 'true', 'yes', 'y', 'on'].includes(String(value || '').trim().toLowerCase());
}

/**
 * Đọc lại file .env (override process.env) để sửa .env khi CLI đang chạy vẫn có hiệu lực.
 * Biến tùy chọn không còn trong .env thì bỏ khỏi process.env.
 */
export function reloadDotEnv(envFile = path.join(process.cwd(), '.env')) {
  const envResult = dotenv.config({ path: envFile, override: true });
  if (envResult.error) {
    throw new Error(`Không thể reload file .env: ${envResult.error.message}`);
  }
  const parsed = envResult.parsed || {};
  for (const key of OPTIONAL_ENV_KEYS) {
    if (!Object.prototype.hasOwnProperty.call(parsed, key)) {
      delete process.env[key];
    }
  }
}

/**
 * Tách buildType `${type}-${environment}` (vd cdn-sandbox) và buildTarget
 * (`<folder>` với apk/ipa, `<folder>/<os>` với cdn).
 */
export function parseBuildConfig(buildType, buildTarget) {
  const [type, environment, ...rest] = String(buildType || '').split('-');
  if (!BUILD_TYPES.has(type) || !ENVIRONMENTS.has(environment) || rest.length > 0) {
    throw new Error(`Build type không hợp lệ: ${buildType} (cần <apk|ipa|cdn>-<live|sandbox|dev>)`);
  }

  const [folder, os, ...extra] = String(buildTarget || '').split('/');
  if (!folder || extra.length > 0) {
    throw new Error(`Build target không hợp lệ: ${buildTarget}`);
  }
  if (type === 'cdn') {
    if (!CDN_OS.includes(os)) {
      throw new Error(`Build target CDN phải có dạng <folder>/android hoặc <folder>/ios: ${buildTarget}`);
    }
  } else if (os !== undefined) {
    throw new Error(`Build target ${type} chỉ là tên folder, không kèm OS: ${buildTarget}`);
  }

  return { type, environment, folder, os: os || null };
}

/**
 * Build the one-shot variables sent to GitLab's create-pipeline API.
 * Pure: chỉ đọc `environment` (mặc định process.env), không gọi API, không in gì;
 * preset / lịch sử chỉ lưu config, không lưu variables.
 *
 * @param {Object} config - { buildType, buildTarget } (như preset / lịch sử)
 * @param {Object} environment - Nguồn biến .env (mặc định process.env)
 */
export function buildPipelineVariables(config, environment = process.env) {
  const { type, environment: env, folder, os } = parseBuildConfig(config.buildType, config.buildTarget);

  // Job name hiển thị trong thông báo, theo tên job của tools/ci/generate_*_pipeline.sh
  const jobName = (os ? [type, folder, os, env] : [type, folder, env]).join('-');

  const variables = [
    { key: 'TRIGGER_SOURCE', value: 'cli' },
    { key: 'BUILD_TYPE', value: type },
    { key: 'ENVIRONMENT', value: env },
    { key: 'BUILD_FOLDER_CLI', value: folder },
    { key: 'JOB_NAME_CLI', value: jobName },
    { key: 'ENABLE_RELEASE_LOG', value: isTruthyEnv(environment.ENABLE_RELEASE_LOG) ? 'true' : 'false' }
  ];
  // BUILD_OS mặc định android bên CI: CDN iOS bắt buộc gửi BUILD_OS=ios
  if (os) variables.push({ key: 'BUILD_OS', value: os });

  return { variables, type, environment: env, folder, os, jobName };
}

/**
 * Chạy fn cho từng item, tối đa `limit` request song song (tránh dồn hàng trăm request lên GitLab).
 */
async function mapLimit(items, limit, fn) {
  const results = new Array(items.length);
  let next = 0;
  const workers = Array.from({ length: Math.min(limit, items.length) }, async () => {
    while (next < items.length) {
      const index = next++;
      results[index] = await fn(items[index], index);
    }
  });
  await Promise.all(workers);
  return results;
}

/**
 * GitHandler - Xử lý tất cả các thao tác liên quan đến Git và GitLab API
 */
class GitHandler {
  constructor() {
    this.git = simpleGit();
    this.cacheFile = cacheFile;
    this.persistentCacheLoaded = false;

    // Runtime cache
    this.cache = {
      branches: null,
      buildTargets: new Map(), // key: `${buildType}-${branch}`, value: targets array
      projectId: null
    };
  }

  /**
   * Load branches và build targets đã lưu từ các lần chạy CLI trước.
   */
  async loadPersistentCache() {
    if (this.persistentCacheLoaded) return;
    this.persistentCacheLoaded = true;

    try {
      if (!await fs.pathExists(this.cacheFile)) return;

      const data = await fs.readJson(this.cacheFile);
      if (!data || typeof data !== 'object') return;

      if (Array.isArray(data.branches) && data.branches.length > 0) {
        this.cache.branches = data.branches;
      }

      const buildTargets = data.buildTargets;
      if (!buildTargets || typeof buildTargets !== 'object' || Array.isArray(buildTargets)) return;

      for (const [key, targets] of Object.entries(buildTargets)) {
        if (Array.isArray(targets)) {
          this.cache.buildTargets.set(key, targets);
        }
      }
    } catch (error) {
      // Cache chỉ là tối ưu phụ; file lỗi thì quét lại từ GitLab.
      this.cache.branches = null;
      this.cache.buildTargets.clear();
    }
  }

  /**
   * Lưu branches và build targets để lần chạy CLI sau không phải quét lại.
   */
  async savePersistentCache() {
    try {
      await fs.outputJson(this.cacheFile, {
        version: 1,
        branches: this.cache.branches,
        buildTargets: Object.fromEntries(this.cache.buildTargets)
      }, { spaces: 2 });
    } catch (error) {
      // Không để lỗi ghi cache chặn flow build.
      console.log(chalk.yellow(`Không thể lưu cache: ${error.message}`));
    }
  }

  /**
   * Generic GitLab API call với auto projectId và Authorization
   * @param {string} endpoint - API endpoint (không bao gồm /projects/{id} prefix)
   * @param {string} method - HTTP method (GET, POST, PUT, DELETE)
   * @param {Object} options - Axios options (params, data, etc.)
   * @returns {Promise<Object>} - Response data
   */
  async callGitLabAPI(endpoint, method = 'GET', options = {}) {
    try {
      // Tự động lấy projectId nếu chưa có trong cache
      if (!this.cache.projectId) {
        this.cache.projectId = await this.getProjectId();
      }

      const baseURL = this.getGitLabApiUrl();
      let url;

      // Nếu endpoint bắt đầu với /projects thì dùng trực tiếp, ngược lại thêm projectId
      if (endpoint.startsWith('/projects')) {
        url = `${baseURL}${endpoint}`;
      } else if (endpoint.startsWith('/')) {
        url = `${baseURL}/projects/${this.cache.projectId}${endpoint}`;
      } else {
        url = `${baseURL}/projects/${this.cache.projectId}/${endpoint}`;
      }

      const config = {
        method: method.toLowerCase(),
        url: url,
        headers: {
          'Authorization': `Bearer ${process.env.ACCESS_TOKEN}`,
          'Content-Type': 'application/json',
          ...options.headers
        },
        ...options
      };

      const response = await axios(config);
      return response.data;
    } catch (error) {
      throw new Error(`GitLab API call failed: ${error.message}`);
    }
  }

  /**
   * Validate GitLab access token (đọc thông tin project, chỉ GET)
   */
  async validateToken() {
    try {
      if (!this.cache.projectId) {
        this.cache.projectId = await this.getProjectId();
      }
      return await this.callGitLabAPI(`/projects/${this.cache.projectId}`);
    } catch (error) {
      throw new Error(`Token không hợp lệ hoặc không có quyền truy cập project: ${error.message}`);
    }
  }

  /**
   * Lấy GitLab API URL từ environment hoặc mặc định
   */
  getGitLabApiUrl() {
    return process.env.GITLAB_URL || 'https://gitlab.zingplay.com/api/v4';
  }

  /**
   * Lấy project ID từ git remote hoặc environment variable
   */
  async getProjectId() {
    // Lấy project ID từ environment variable nếu có
    if (process.env.GITLAB_PROJECT_ID) {
      return process.env.GITLAB_PROJECT_ID;
    }

    const remotes = await this.git.getRemotes(true);
    const origin = remotes.find(remote => remote.name === 'origin');

    if (origin) {
      // Extract project path từ URL (hỗ trợ cả .git và không .git:
      // origin của repo này là https://gitlab.zingplay.com/ica/ica_client_gd)
      const match = origin.refs.fetch.match(/[:/]([^/]+\/[^/]+?)(?:\.git)?\/?$/);
      if (match) {
        return encodeURIComponent(match[1]);
      }
    }

    throw new Error('Không thể xác định Project ID. Vui lòng set GITLAB_PROJECT_ID trong .env');
  }

  /**
   * Lấy danh sách file/thư mục (1 cấp) từ remote repository, tự lật trang.
   * Thư mục không tồn tại trên branch thì trả về [].
   */
  async getRepositoryTree(treePath = '', ref = 'main') {
    const perPage = 100;
    const items = [];
    try {
      for (let page = 1; ; page++) {
        const pageItems = await this.callGitLabAPI('repository/tree', 'GET', {
          params: {
            path: treePath,
            ref: ref,
            recursive: false,
            per_page: perPage,
            page: page
          }
        });
        items.push(...pageItems);
        if (pageItems.length < perPage) break;
      }
      return items;
    } catch (error) {
      if (error.message.includes('404')) {
        return []; // Thư mục không tồn tại
      }
      throw new Error(`Không thể lấy thông tin thư mục ${treePath}: ${error.message}`);
    }
  }

  /**
   * Đọc nội dung file từ remote repository
   */
  async getFileContent(filePath, ref = 'main') {
    try {
      const response = await this.callGitLabAPI(`repository/files/${encodeURIComponent(filePath)}`, 'GET', {
        params: {
          ref: ref
        }
      });

      // GitLab trả về content dưới dạng base64, cần decode
      const content = Buffer.from(response.content, 'base64').toString('utf8');
      return content;
    } catch (error) {
      if (error.message.includes('404')) {
        return null; // File không tồn tại
      }
      throw new Error(`Không thể đọc file ${filePath}: ${error.message}`);
    }
  }

  /**
   * Kiểm tra một .build/<folder>/<os>/ có đủ để build loại `type` không.
   * Cùng điều kiện với tools/ci/generate_*_pipeline.sh:
   * - apk: android/config.json + android/icons/
   * - ipa: ios/config.json có team_index
   * - cdn: <os>/config.json (set_server_env.sh) + <os>/cdn.json (zunner pack-godot)
   */
  async isBuildableOs(type, folder, os, branch) {
    const osPath = `${BUILD_ROOT}/${folder}/${os}`;
    const entries = await this.getRepositoryTree(osPath, branch);
    const has = (name, kind) => entries.some(entry => entry.name === name && entry.type === kind);

    if (!has('config.json', 'blob')) return false;

    switch (type) {
      case 'apk':
        return has('icons', 'tree');
      case 'ipa': {
        const configContent = await this.getFileContent(`${osPath}/config.json`, branch);
        try {
          const config = JSON.parse(configContent);
          return config.team_index !== undefined && config.team_index !== null && config.team_index !== '';
        } catch (error) {
          // Không parse được config.json thì bỏ qua
          return false;
        }
      }
      case 'cdn':
        return has('cdn.json', 'blob');
      default:
        return true;
    }
  }

  /**
   * Quét và lấy danh sách build targets từ .build/ của branch trên remote.
   * value: `<folder>` với apk / ipa, `<folder>/<os>` với cdn.
   */
  async scanBuildTargets(buildType, branch = 'main', forceRefresh = false) {
    const cacheKey = `${buildType}-${branch}`;

    // Load persistent cache trước để khi save không mất các key khác
    await this.loadPersistentCache();

    // Kiểm tra cache trước (bỏ qua nếu reload)
    if (!forceRefresh && this.cache.buildTargets.has(cacheKey)) {
      console.log(chalk.gray(`📋 Sử dụng build targets từ cache cho ${buildType} - ${branch}...`));
      return this.cache.buildTargets.get(cacheKey);
    }

    const [type] = buildType.split('-');

    try {
      // Lấy danh sách thư mục trong .build/ từ remote repository
      const buildTree = await this.getRepositoryTree(BUILD_ROOT, branch);
      const folders = buildTree.filter(item => item.type === 'tree').map(item => item.name);

      // Mỗi cặp folder / os cần kiểm tra
      const osList = type === 'cdn' ? CDN_OS : [type === 'ipa' ? 'ios' : 'android'];
      const candidates = folders.flatMap(folder => osList.map(os => ({ folder, os })));

      const buildable = await mapLimit(candidates, 8, ({ folder, os }) => this.isBuildableOs(type, folder, os, branch));

      const targets = [];
      candidates.forEach(({ folder, os }, index) => {
        if (!buildable[index]) return;
        if (type === 'cdn') {
          targets.push({ name: `📁 ${folder}/${os === 'ios' ? '🍎' : '🤖'} ${os}`, value: `${folder}/${os}` });
        } else {
          targets.push({ name: `📁 ${folder}`, value: folder });
        }
      });

      // Cache kết quả
      this.cache.buildTargets.set(cacheKey, targets);
      await this.savePersistentCache();

      return targets;
    } catch (error) {
      throw new Error(`Không thể quét build targets từ branch ${branch}: ${error.message}`);
    }
  }

  /**
   * Lấy danh sách branches từ remote repository
   */
  async getBranches(forceRefresh = false) {
    // Load persistent cache trước để khi save không mất build targets đã cache
    await this.loadPersistentCache();

    // Kiểm tra cache trước (bỏ qua nếu reload)
    if (!forceRefresh && this.cache.branches) {
      console.log(chalk.gray('📋 Sử dụng danh sách branches từ cache...'));
      return this.cache.branches;
    }

    const spinner = ora('Đang lấy danh sách branches...').start();

    try {
      // Đồng bộ thông tin nhánh từ remote để tránh dữ liệu local bị cũ
      // --no-recurse-submodules: chỉ cần branch list của superproject; tránh fail
      // khi một branch khác trỏ tới submodule commit đã bị xóa trên remote
      await this.git.fetch(['--all', '--prune', '--no-recurse-submodules']);
      const branches = await this.git.branch(['-r']);

      // Lấy thông tin commit date cho mỗi branch để sort theo thời gian
      const branchList = [];
      for (const branch of branches.all) {
        if (branch.startsWith('origin/') && !branch.includes('HEAD')) {
          const branchName = branch.replace('origin/', '');
          try {
            const log = await this.git.log([`origin/${branchName}`, '-n', '1']);
            const lastCommitDate = new Date(log.latest.date);
            branchList.push({ name: branchName, date: lastCommitDate });
          } catch (error) {
            // Nếu không lấy được log thì vẫn thêm branch với date mặc định
            branchList.push({ name: branchName, date: new Date(0) });
          }
        }
      }

      // Sort theo last commit mới nhất đến cũ nhất
      branchList.sort((a, b) => b.date - a.date);
      const sortedBranches = branchList.map(branch => branch.name);

      // Cache kết quả (persist sang AppData)
      this.cache.branches = sortedBranches;
      await this.savePersistentCache();

      spinner.succeed('✅ Đã tải danh sách branches');

      if (branchList.length === 0) {
        throw new Error('Không tìm thấy branches');
      }

      return sortedBranches;
    } catch (error) {
      spinner.fail('❌ Lỗi khi lấy danh sách branches');
      throw error;
    }
  }

  /**
   * Trigger GitLab pipeline
   *
   * @param {string} branch - Nhánh build
   * @param {Object} config - { buildType, buildTarget } (xem buildPipelineVariables)
   */
  async triggerPipeline(branch, config) {
    const spinner = ora(`Đang trigger pipeline cho ${config.buildTarget}...`).start();

    try {
      reloadDotEnv();

      // Lỗi config (build type / target sai) báo ngay, trước khi gọi API
      const { variables, jobName, os } = buildPipelineVariables(config, process.env);
      const enableReleaseLog = variables.find(variable => variable.key === 'ENABLE_RELEASE_LOG').value;

      const pipelineData = {
        ref: branch,
        variables: variables
      };

      const response = await this.callGitLabAPI('pipeline', 'POST', {
        data: pipelineData
      });

      spinner.succeed('✅ Pipeline đã được trigger thành công!');

      console.log(chalk.green('\n📊 Thông tin Pipeline:'));
      console.log(`• ID: ${response.id}`);
      console.log(`• Branch: ${branch}`);
      console.log(`• Job Name: ${jobName}`);
      console.log(`• Build Type: ${config.buildType}`);
      console.log(`• Target: ${config.buildTarget}`);
      if (os) console.log(`• OS: ${os}`);
      console.log(`• Release Log: ${enableReleaseLog}`);
      console.log(`• URL: ${response.web_url}`);

      return {
        id: response.id,
        url: response.web_url,
        branch: branch,
        buildType: config.buildType,
        buildTarget: config.buildTarget,
        jobName: jobName
      };

    } catch (error) {
      spinner.fail('❌ Lỗi khi trigger pipeline');
      throw error;
    }
  }
}

export default GitHandler;

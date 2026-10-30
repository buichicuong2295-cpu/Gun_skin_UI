import inquirer from 'inquirer';
import fs from 'fs-extra';
import path from 'path';
import chalk from 'chalk';

// === ENUMS & CONSTANTS ===
const Actions = {
  NEXT: 'next',
  BACK: 'back',
  EXIT: 'exit',
  SUCCESS: 'success',
  CONFIRM: 'confirm',
  RELOAD: 'reload'
};

const Steps = {
  BRANCH: 'branch',
  BUILD_TYPE: 'buildType',
  BUILD_TARGET: 'buildTarget',
  CONFIRM: 'confirm'
};

const NavigationConstants = {
  BACK: '__BACK__',
  EXIT: '__EXIT__',
  RELOAD: '__RELOAD__'
};

const Messages = {
  CURRENT_STEP: '📍 Bước hiện tại:',
  BRANCH_SELECTED: '   Branch đã chọn:',
  BUILD_TYPE_SELECTED: '   Build type đã chọn:',
  NAVIGATION_BACK: '⬅️  Quay lại bước trước',
  NAVIGATION_EXIT: '❌ Thoát',
  CONFIRM_BUILD: '✅ Xác nhận và trigger pipeline',
  CONFIRM_PRESET: '✅ Xác nhận',
  CANCEL_OPERATION: '👋 Đã hủy thao tác',
  AUTO_BACK_TO_BRANCH: '⬅️  Tự động quay lại chọn branch...',
  AUTO_BACK_TO_BUILD_TYPE: '⬅️  Tự động quay lại chọn loại build...',
  AUTO_BACK_TO_BUILD_TARGET: '⬅️  Tự động quay lại chọn build target...',
  RETRY: '🔄 Thử lại...'
};

// value = `${type}-${environment}`, khớp BUILD_TYPE / ENVIRONMENT bên .gitlab-ci.yml
const BuildTypeTree = [
  {
    key: 'cdn',
    label: '📦 CDN',
    children: [
      { name: 'Live', value: 'cdn-live' },
      { name: 'Sandbox', value: 'cdn-sandbox' },
      { name: 'Dev', value: 'cdn-dev' }
    ]
  },
  {
    key: 'apk',
    label: '📱 APK',
    children: [
      { name: 'Live', value: 'apk-live' },
      { name: 'Sandbox', value: 'apk-sandbox' },
      { name: 'Dev', value: 'apk-dev' }
    ]
  },
  {
    key: 'ipa',
    label: '🍎 IPA',
    children: [
      { name: 'Live', value: 'ipa-live' },
      { name: 'Sandbox', value: 'ipa-sandbox' },
      { name: 'Dev', value: 'ipa-dev' }
    ]
  }
];

const BUILD_TYPE_GROUP_PREFIX = '__GROUP__:';

const Keys = {
  ARROW_LEFT: '\u001b[D',
  ARROW_RIGHT: '\u001b[C',
  ARROW_DOWN: '\u001b[B',
  ARROW_UP: '\u001b[A',
  ENTER: '\r',
  SPACE: ' ',
}

/**
 * ConsoleHandler - Xử lý tất cả các tương tác với console và stdin
 */
class ConsoleHandler {
  constructor(baseDir) {
    this.baseDir = baseDir;
    this.envFile = path.join(this.baseDir, '.env');
  }

  /**
   * Tạo file .env nếu chưa có
   */
  async createEnvFile() {
    console.log(chalk.yellow('\n⚠️  Không tìm thấy file .env'));
    
    const { createEnv } = await inquirer.prompt([{
      type: 'confirm',
      name: 'createEnv',
      message: 'Bạn có muốn tạo file .env không?',
      default: true
    }]);

    if (!createEnv) {
      throw new Error('Cần file .env để tiếp tục');
    }

    await this.promptAccessToken();
  }

  /**
   * Nhập GitLab Personal Access Token
   */
  async promptAccessToken() {
    console.log(chalk.cyan('\n📝 Cần GitLab Personal Access Token để tiếp tục:'));
    console.log('1. Đi tới GitLab → User Settings → Access Tokens');
    console.log('2. Tạo token mới với quyền: api, read_repository');
    console.log('3. Copy token và paste vào đây\n');

    const { token } = await inquirer.prompt([{
      type: 'password',
      name: 'token',
      message: 'Nhập GitLab Personal Access Token:',
      validate: input => input.length > 0 || 'Token không được để trống'
    }]);

    // Ghi vào .env
    const envContent = await fs.pathExists(this.envFile) 
      ? await fs.readFile(this.envFile, 'utf8') 
      : '';
    
    const updatedContent = envContent.includes('ACCESS_TOKEN=')
      ? envContent.replace(/ACCESS_TOKEN=.*/, `ACCESS_TOKEN=${token}`)
      : envContent + `\nACCESS_TOKEN=${token}\n`;

    await fs.writeFile(this.envFile, updatedContent);
    process.env.ACCESS_TOKEN = token;
  }

  /**
   * Chọn branch với tính năng quay lại
   */
  async selectBranchWithBack(state, branches) {
    const choices = branches.map(branch => ({ name: `🌿 ${branch}`, value: branch }));

    return await this.promptWithNavigation({
      type: 'list',
      name: 'selectedBranch',
      message: 'Chọn branch để build:',
      choices: choices,
      pageSize: 10,
      allowBack: true,
      default: state.branch || null,
      reloadLabel: 'Reload danh sách branch'
    });
  }

  /**
   * Chọn build type với tính năng quay lại
   */
  async selectBuildTypeWithBack(state) {
    console.log(chalk.cyan(`\n${Messages.CURRENT_STEP} Chọn loại build`));
    console.log(chalk.gray(`${Messages.BRANCH_SELECTED} ${state.branch}`));

    // Dạng cây: Enter ở mục cha (CDN/APK/IPA) để mở/đóng, Enter ở mục con để chọn.
    // Mỗi lúc chỉ mở 1 nhóm cho gọn. Quay lại bước trước thì mở sẵn nhóm của buildType cũ.
    const groupOf = value => BuildTypeTree.find(group => group.children.some(child => child.value === value));
    const initialGroup = state.buildType ? groupOf(state.buildType) : null;
    let expandedKey = initialGroup ? initialGroup.key : null;
    let pointer = state.buildType || null;
    let isFirstPrompt = true;

    while (true) {
      const choices = [];
      for (const group of BuildTypeTree) {
        const isOpen = group.key === expandedKey;
        choices.push({
          name: `${isOpen ? '▾' : '▸'} ${group.label}`,
          value: BUILD_TYPE_GROUP_PREFIX + group.key,
          short: group.label
        });
        if (!isOpen) continue;
        group.children.forEach((child, index) => {
          const branchChar = index === group.children.length - 1 ? '└─' : '├─';
          choices.push({
            name: `   ${branchChar} ${child.name}`,
            value: child.value,
            short: `${group.label} ${child.name}`
          });
        });
      }

      // Xóa dòng answer của lần prompt trước để menu mở/đóng tại chỗ, không trôi xuống
      if (!isFirstPrompt) {
        process.stdout.write('\u001b[1A\u001b[2K');
      }
      isFirstPrompt = false;

      const result = await this.promptWithNavigation({
        type: 'list',
        name: 'buildType',
        message: 'Chọn loại build:',
        choices: choices,
        pageSize: 15,
        allowBack: true,
        default: pointer
      });

      const isGroup = result.action === Actions.NEXT && String(result.value).startsWith(BUILD_TYPE_GROUP_PREFIX);
      if (!isGroup) {
        return result;
      }

      const key = result.value.slice(BUILD_TYPE_GROUP_PREFIX.length);
      if (key === expandedKey) {
        expandedKey = null;
        pointer = result.value;
      } else {
        expandedKey = key;
        pointer = BuildTypeTree.find(group => group.key === key).children[0].value;
      }
    }
  }

  /**
   * Chọn build target với tính năng quay lại
   */
  async selectBuildTargetWithBack(state, availableTargets) {
    if (availableTargets.length === 0) {
      throw new Error(`Không tìm thấy build target hợp lệ cho ${state.buildType}`);
    }

    console.log(chalk.cyan(`\n${Messages.CURRENT_STEP} Chọn build target`));
    console.log(chalk.gray(`${Messages.BRANCH_SELECTED} ${state.branch}`));
    console.log(chalk.gray(`${Messages.BUILD_TYPE_SELECTED} ${state.buildType}`));

    const singleSelectResult = await this.promptWithNavigation({
      type: 'list',
      name: 'buildTarget',
      message: 'Chọn build target:',
      choices: availableTargets,
      allowBack: true,
      default: state.buildTarget || null,
      enablePrefixJump: true,
      reloadLabel: 'Reload build targets'
    });

    return singleSelectResult;
  }

  /**
   * Xác nhận thông tin và chuẩn bị trigger
   */
  async confirmAndTrigger(state) {
    console.log(chalk.cyan('\n📍 Xác nhận thông tin build:'));
    console.log(chalk.gray(`   Branch: ${state.branch}`));
    console.log(chalk.gray(`   Build type: ${state.buildType}`));
    console.log(chalk.gray(`   Build target: ${state.buildTarget}`));

    const choices = [
      { name: Messages.CONFIRM_BUILD, value: Actions.CONFIRM }
    ];

    const result = await this.promptWithNavigation({
      type: 'list',
      name: 'action',
      message: 'Bạn có muốn tiếp tục trigger pipeline?',
      choices: choices,
      allowBack: true
    });

    return result;
  }

  async confirmLiveReleaseLogWarning(configs) {
    console.log(chalk.red.bold('\nCẢNH BÁO: ENABLE_RELEASE_LOG đang bật cho build LIVE.'));
    console.log(chalk.yellow('Thông báo của các pipeline LIVE sau sẽ ghi "Enable Release Log":'));
    configs.forEach((config, index) => {
      console.log(chalk.yellow(`   ${index + 1}. ${config.buildType} - ${config.buildTarget} (${config.branch})`));
    });

    const { confirmed } = await inquirer.prompt([{
      type: 'confirm',
      name: 'confirmed',
      message: 'Bạn chắc chắn muốn tiếp tục?',
      default: false
    }]);

    return confirmed ? { action: Actions.CONFIRM } : { action: Actions.BACK };
  }

  /**
   * Hiển thị hướng dẫn điều hướng
   */
  showNavigationGuide() {
    console.log(chalk.blue('\n🎮 Hướng dẫn điều hướng:'));
    console.log(chalk.gray('• ↑↓ : Di chuyển giữa các tùy chọn (ở đầu bấm lên → nhảy xuống cuối, ở cuối bấm xuống → nhảy lên đầu)'));
    console.log(chalk.gray('• Enter : Xác nhận lựa chọn (ở loại build: Enter mục cha CDN/APK/IPA để mở/đóng)'));
    console.log(chalk.gray('• ← : Quay lại bước trước'));
    console.log(chalk.gray('• Chọn "[←] Quay lại bước trước" hoặc "[Esc] Thoát" ở cuối danh sách'));
    console.log(chalk.gray('• Ctrl+C : Thoát nhanh\n'));
  }

  /**
   * Prompt với tính năng điều hướng bằng phím tắt
   */
  async promptWithNavigation(options) {
    // Lưu lại danh sách lựa chọn gốc (không gồm điều hướng)
    const baseChoices = [...options.choices];
    // Thêm các lựa chọn điều hướng đặc biệt vào choices
    const navigationChoices = [...baseChoices];
    
    // Thêm separator và navigation options
    if (options.allowBack || true) { // Luôn hiển thị để user biết
      navigationChoices.push(new inquirer.Separator());
      if (options.reloadLabel && !options.disableNavigationSelection) {
        navigationChoices.push({ name: `🔄 ${options.reloadLabel}`, value: NavigationConstants.RELOAD });
      }
      if (options.allowBack && !options.disableNavigationSelection) {
        navigationChoices.push({ name: Messages.NAVIGATION_BACK, value: NavigationConstants.BACK });
      }
      if (!options.disableNavigationSelection) {
        navigationChoices.push({ name: Messages.NAVIGATION_EXIT, value: NavigationConstants.EXIT });
      }
    }

    const promptOptions = {
      ...options,
      choices: navigationChoices,
      // loop=false: inquirer KHÔNG xoay danh sách khi con trỏ chạm đầu/cuối (giữ thứ tự hiển thị),
      // và clamp con trỏ tại đó. Việc "wrap" đầu <-> cuối được tự xử lý trong onData bên dưới.
      loop: false,
      pageSize: options.pageSize || 10
    };

    // Theo dõi vị trí con trỏ (tính cả navigation, KHÔNG tính Separator vì inquirer
    // đánh index trên realChoices đã loại separator)
    const baseLen = baseChoices.length;
    const navCount = 0
      + (options.reloadLabel && !options.disableNavigationSelection ? 1 : 0)
      + (options.allowBack && !options.disableNavigationSelection ? 1 : 0)
      + (!options.disableNavigationSelection ? 1 : 0);
    const totalLen = baseLen + navCount;

    // Tính vị trí bắt đầu dựa trên default
    let pointerIndex = 0;
    if (typeof options.default === 'number') {
      pointerIndex = Math.max(0, Math.min(baseLen - 1, options.default));
    } else if (options.default != null) {
      if (options.type === 'list') {
        const defVal = options.default;
        const idx = baseChoices.findIndex(c => (c && typeof c === 'object' ? c.value : c) === defVal);
        if (idx >= 0) pointerIndex = idx;
      } else if (options.type === 'checkbox') {
        const defArr = Array.isArray(options.default) ? options.default : [];
        if (defArr.length > 0) {
          const idx = baseChoices.findIndex(c => (c && typeof c === 'object' ? c.value : c) === defArr[0]);
          if (idx >= 0) pointerIndex = idx;
        }
      }
    }

    // Cờ xem user đã từng toggle lựa chọn bằng phím Space ở checkbox chưa
    let hasSpaceToggle = false;

    const stdin = process.stdin;

    // Promise trả về từ inquirer.prompt(); có .ui.activePrompt là instance ListPrompt/CheckboxPrompt
    let promptPromise = null;

    const getActivePrompt = () => {
      const prompt = promptPromise && promptPromise.ui && promptPromise.ui.activePrompt;
      return prompt && typeof prompt.render === 'function' ? prompt : null;
    };

    // Đặt con trỏ của prompt về targetIndex (index trên realChoices) mà không render
    const setPromptPointer = (prompt, targetIndex) => {
      if ('pointer' in prompt) prompt.pointer = targetIndex;   // checkbox
      else prompt.selected = targetIndex;                       // list
    };

    // Nhảy thẳng con trỏ từ fromIndex tới targetIndex (index trên realChoices) và render
    // đúng 1 lần, không giật. Fallback: bắn chuỗi phím nếu không lấy được instance prompt
    // (mỗi phím = 1 lần render).
    const jumpTo = (fromIndex, targetIndex) => {
      const prompt = getActivePrompt();
      if (prompt) {
        setPromptPointer(prompt, targetIndex);
        prompt.render();
        return;
      }
      const diff = targetIndex - fromIndex;
      if (diff > 0) stdin.emit('data', Keys.ARROW_DOWN.repeat(diff));
      else if (diff < 0) stdin.emit('data', Keys.ARROW_UP.repeat(-diff));
    };

    const onData = (data) => {
      const str = data.toString();
      if (options.enablePrefixJump && options.type === 'list' && /^[a-z0-9_-]$/i.test(str)) {
        const searchChar = str.toLowerCase();
        const targetIndex = baseChoices.findIndex(choice => {
          const value = choice && typeof choice === 'object' ? choice.value : choice;
          return String(value || '').toLowerCase().startsWith(searchChar);
        });

        if (targetIndex >= 0) {
          jumpTo(pointerIndex, targetIndex);
          pointerIndex = targetIndex;
        }
        return;
      }

      // Left arrow -> Back (if allowed): auto navigate to Back option and submit
      if (str === Keys.ARROW_LEFT && options.allowBack) {
        // Nếu navigation bị vô hiệu hóa lựa chọn (ở bước checkbox build target), bắn sự kiện back trực tiếp
        if (options.disableNavigationSelection) {
          // Chèn tạm một back logic: đi xuống separator rồi Enter không chọn (để không ảnh hưởng danh sách)
          // sau đó trả về back bằng cách emit Enter tại back ảo
          // Nhưng đơn giản hơn là ném một Enter ở cuối để prompt hoàn tất, ta sẽ xử lý khi parse kết quả
          stdin.emit('data', Keys.ENTER);
          return;
        }
        // Đặt thẳng con trỏ vào "Quay lại" (ngay sau Reload nếu có) rồi Enter,
        // thay vì bắn hàng loạt phím xuống (mỗi phím = 1 lần render, nhìn thấy giật).
        const backIndex = baseLen + (options.reloadLabel ? 1 : 0);
        const submitKeys = options.type === 'checkbox' ? Keys.SPACE + Keys.ENTER : Keys.ENTER;
        const prompt = getActivePrompt();
        if (prompt) {
          setPromptPointer(prompt, backIndex);
          pointerIndex = backIndex;
          stdin.emit('data', submitKeys);
          return;
        }
        // Fallback: loop=false giữ con trỏ ở item cuối (Exit), lên một bước để chọn Back.
        stdin.emit('data', Keys.ARROW_DOWN.repeat(totalLen + 1) + Keys.ARROW_UP + submitKeys);
        return;
      }

      // Theo dõi con trỏ với phím lên/xuống. Vì loop=false nên inquirer clamp ở đầu/cuối
      // (bấm tiếp thì đứng yên, render lại cùng nội dung). Khi user bấm lên ở đầu (hoặc
      // xuống ở cuối) thì tự nhảy sang đầu kia bằng jumpTo(). Dùng nextTick để phím gốc
      // được inquirer xử lý xong trước khi nhảy, không phụ thuộc thứ tự listener trên stdin.
      if (str === Keys.ARROW_DOWN) { // down
        if (pointerIndex >= totalLen - 1) {
          const fromIndex = pointerIndex;
          pointerIndex = 0;
          process.nextTick(() => jumpTo(fromIndex, 0));
        } else {
          pointerIndex++;
        }
      }
      if (str === Keys.ARROW_UP) { // up
        if (pointerIndex <= 0) {
          const fromIndex = pointerIndex;
          pointerIndex = totalLen - 1;
          process.nextTick(() => jumpTo(fromIndex, totalLen - 1));
        } else {
          pointerIndex--;
        }
      }

      // Đánh dấu đã toggle
      if (options.type === 'checkbox' && str === Keys.SPACE) {
        hasSpaceToggle = true;
      }
    };

    try {
      stdin.on('data', onData);

      promptPromise = inquirer.prompt([promptOptions]);
      const answers = await promptPromise;
      const fieldName = options.name;
      const value = answers[fieldName];

      if (Array.isArray(value)) {
        if (value.includes(NavigationConstants.BACK)) {
          return { action: Actions.BACK };
        }
        if (value.includes(NavigationConstants.EXIT)) {
          return { action: Actions.EXIT };
        }
        if (value.includes(NavigationConstants.RELOAD)) {
          return { action: Actions.RELOAD };
        }

        // Nếu là checkbox, user nhấn Enter ngay (không toggle) => value rỗng
        if (options.type === 'checkbox' && value.length === 0 && !hasSpaceToggle) {
          // Nếu navigation bị vô hiệu hóa lựa chọn (checkbox build target), coi như Enter để chọn mục đang trỏ
          // Ngược lại: chọn mục đang trỏ tới
          const choice = baseChoices[Math.max(0, Math.min(baseLen - 1, pointerIndex))];
          const chosenValue = (choice && typeof choice === 'object') ? choice.value : choice;
          return { action: Actions.NEXT, value: [chosenValue] };
        }

        return { action: Actions.NEXT, value: value };
      }

      if (value === NavigationConstants.BACK) {
        return { action: Actions.BACK };
      }
      if (value === NavigationConstants.EXIT) {
        return { action: Actions.EXIT };
      }
      if (value === NavigationConstants.RELOAD) {
        return { action: Actions.RELOAD };
      }

      return { action: Actions.NEXT, value: value };
    } catch (error) {
      // Handle Ctrl+C hoặc lỗi khác
      return { action: Actions.EXIT };
    } finally {
      stdin.off('data', onData);
    }
  }
}

// Export các constants để các module khác có thể sử dụng
export { Actions, Steps, NavigationConstants, Messages, Keys };
export default ConsoleHandler;

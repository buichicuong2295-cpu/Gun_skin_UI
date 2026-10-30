#!/usr/bin/env node

import fs from 'fs-extra';
import path from 'path';
import { fileURLToPath } from 'url';
import chalk from 'chalk';
import ora from 'ora';
import dotenv from 'dotenv';
import ConsoleHandler, { Actions, Steps, Messages } from './ConsoleHandler.js';
import { historyFile } from './paths.js';
import { reloadDotEnv, isTruthyEnv } from './GitHandler.js';

dotenv.config();

class IcaCITrigger {
  constructor() {
    this.baseDir = process.cwd();
    this.envFile = path.join(this.baseDir, '.env');
    this.presetFile = path.join(this.baseDir, 'build_preset.json');
    this.historyFile = historyFile;

    // Initialize handlers
    this.gitHandler = null;
    this.consoleHandler = new ConsoleHandler(this.baseDir);
  }

  async getGitHandler() {
    if (!this.gitHandler) {
      const { default: GitHandler } = await import('./GitHandler.js');
      this.gitHandler = new GitHandler();
    }
    return this.gitHandler;
  }

  async run() {
    try {
      console.log(chalk.blue.bold('🎮 iCá Godot CI Pipeline Trigger Tool\n'));

      // Bước 1: Setup environment và authentication
      await this.setupEnvironment();

      // Bước 2: Chọn mode (build thường, preset, history)
      await this.runMainFlow();

    } catch (error) {
      console.error(chalk.red('❌ Lỗi:'), error.message);
      process.exit(1);
    }
  }

  async setupEnvironment() {
    const spinner = ora('Kiểm tra cấu hình môi trường...').start();

    try {
      // Kiểm tra file .env
      if (!await fs.pathExists(this.envFile)) {
        spinner.stop();
        await this.consoleHandler.createEnvFile();
        spinner.start('Kiểm tra lại cấu hình...');
      }

      // Kiểm tra ACCESS_TOKEN
      if (!process.env.ACCESS_TOKEN) {
        spinner.stop();
        await this.consoleHandler.promptAccessToken();
        spinner.start('Kiểm tra lại cấu hình...');
      }

      // Khởi tạo file JSON nếu chưa có
      await this.initializeJsonFiles();

      spinner.succeed('✅ Cấu hình môi trường sẵn sàng');

    } catch (error) {
      spinner.fail('❌ Lỗi cấu hình môi trường');
      throw error;
    }
  }

  async initializeJsonFiles() {
    // Tạo file preset nếu chưa có
    if (!await fs.pathExists(this.presetFile)) {
      await fs.writeFile(this.presetFile, JSON.stringify([], null, 2));
    }

    // Tạo file history (AppData) nếu chưa có
    if (!await fs.pathExists(this.historyFile)) {
      await fs.outputFile(this.historyFile, JSON.stringify([], null, 2));
    }
  }

  async runInteractiveFlow() {
    let currentStep = Steps.BRANCH;
    let state = {
      branch: null,
      buildType: null,
      buildTarget: null
    };

    this.consoleHandler.showNavigationGuide();

    while (true) {
      try {
        switch (currentStep) {
          case Steps.BRANCH:
            const branchGitHandler = await this.getGitHandler();
            const branches = await branchGitHandler.getBranches();
            const branchResult = await this.consoleHandler.selectBranchWithBack(state, branches);
            if (branchResult.action === Actions.RELOAD) {
              await branchGitHandler.getBranches(true);
              break; // ở lại bước chọn branch với danh sách mới
            }
            if (branchResult.action === Actions.EXIT) {
              console.log(chalk.yellow(Messages.CANCEL_OPERATION));
              return { action: Actions.EXIT };
            }
            if (branchResult.action === Actions.BACK) {
              return { action: Actions.BACK };
            }
            state.branch = branchResult.value;
            currentStep = Steps.BUILD_TYPE;
            break;

          case Steps.BUILD_TYPE:
            const buildTypeResult = await this.consoleHandler.selectBuildTypeWithBack(state);
            if (buildTypeResult.action === Actions.BACK) {
              currentStep = Steps.BRANCH;
              state.buildType = null;
              state.buildTarget = null;
              break;
            }
            if (buildTypeResult.action === Actions.EXIT) {
              console.log(chalk.yellow(Messages.CANCEL_OPERATION));
              return;
            }
            state.buildType = buildTypeResult.value;
            currentStep = Steps.BUILD_TARGET;
            break;

          case Steps.BUILD_TARGET:
            const spinner = ora('Đang quét build configurations...').start();
            const targetGitHandler = await this.getGitHandler();
            const availableTargets = await targetGitHandler.scanBuildTargets(state.buildType, state.branch);
            spinner.stop();

            const buildTargetResult = await this.consoleHandler.selectBuildTargetWithBack(state, availableTargets);
            if (buildTargetResult.action === Actions.RELOAD) {
              const reloadSpinner = ora(`Đang reload build targets cho ${state.buildType} - ${state.branch}...`).start();
              await targetGitHandler.scanBuildTargets(state.buildType, state.branch, true);
              reloadSpinner.succeed('✅ Đã reload build targets');
              break; // ở lại bước chọn build target với danh sách mới
            }
            if (buildTargetResult.action === Actions.BACK) {
              currentStep = Steps.BUILD_TYPE;
              state.buildTarget = null;
              break;
            }
            if (buildTargetResult.action === Actions.EXIT) {
              console.log(chalk.yellow(Messages.CANCEL_OPERATION));
              return;
            }
            state.buildTarget = buildTargetResult.value;
            currentStep = Steps.CONFIRM;
            break;

          case Steps.CONFIRM:
            const warningResult = await this.confirmLiveReleaseLogIfNeeded([state]);
            if (warningResult.action === Actions.BACK) {
              currentStep = Steps.BUILD_TARGET;
              break;
            }

            const confirmResult = await this.confirmAndTrigger(state);
            if (confirmResult.action === Actions.BACK) {
              currentStep = Steps.BUILD_TARGET;
              break;
            }
            if (confirmResult.action === Actions.EXIT) {
              console.log(chalk.yellow(Messages.CANCEL_OPERATION));
              return;
            }
            if (confirmResult.action === Actions.SUCCESS) {
              console.log(chalk.green('\n🎉 Build đã được trigger thành công!'));
              console.log(chalk.cyan('🔄 Quay về chọn build target để có thể build tiếp...'));
              await new Promise(resolve => setTimeout(resolve, 2000));
              // Quay về bước chọn build target, giữ nguyên state
              currentStep = Steps.BUILD_TARGET;
              break;
            }
            break;
        }
      } catch (error) {
        console.error(chalk.red(`❌ Lỗi ở bước ${currentStep}:`), error.message);

        // Auto quay lại bước trước khi có lỗi
        switch (currentStep) {
          case Steps.BUILD_TYPE:
            console.log(chalk.yellow(Messages.AUTO_BACK_TO_BRANCH));
            currentStep = Steps.BRANCH;
            state.buildType = null;
            state.buildTarget = null;
            break;
          case Steps.BUILD_TARGET:
            console.log(chalk.yellow(Messages.AUTO_BACK_TO_BUILD_TYPE));
            currentStep = Steps.BUILD_TYPE;
            state.buildTarget = null;
            break;
          case Steps.CONFIRM:
            console.log(chalk.yellow(Messages.AUTO_BACK_TO_BUILD_TARGET));
            currentStep = Steps.BUILD_TARGET;
            break;
          default:
            // Nếu lỗi ở bước branch thì retry
            console.log(chalk.yellow(Messages.RETRY));
            break;
        }

        // Delay một chút để user đọc được message
        await new Promise(resolve => setTimeout(resolve, 1500));
      }
    }
  }

  async confirmAndTrigger(state) {
    const result = await this.consoleHandler.confirmAndTrigger(state);

    if (result.action === Actions.BACK) {
      return { action: Actions.BACK };
    }
    if (result.action === Actions.EXIT) {
      return { action: Actions.EXIT };
    }

    // Trigger pipeline cho 1 target
    const config = this.toConfig(state);
    const gitHandler = await this.getGitHandler();
    const pipelineInfo = await gitHandler.triggerPipeline(config.branch, config);
    await this.addToHistory(config, pipelineInfo);
    return { action: Actions.SUCCESS };
  }

  async confirmLiveReleaseLogIfNeeded(configs) {
    reloadDotEnv(this.envFile);

    const warningConfigs = configs.filter(config => this.shouldWarnLiveReleaseLog(config));
    if (warningConfigs.length === 0) {
      return { action: Actions.CONFIRM };
    }

    return await this.consoleHandler.confirmLiveReleaseLogWarning(warningConfigs);
  }

  shouldWarnLiveReleaseLog(config) {
    if (!isTruthyEnv(process.env.ENABLE_RELEASE_LOG)) {
      return false;
    }

    const [type, environment] = String(config.buildType || '').split('-');
    return environment === 'live' && ['apk', 'ipa'].includes(type);
  }


  // === PRESET MANAGEMENT ===
  async loadPresets() {
    try {
      if (!await fs.pathExists(this.presetFile)) {
        return [];
      }
      const content = await fs.readFile(this.presetFile, 'utf8');
      return JSON.parse(content);
    } catch (error) {
      return [];
    }
  }

  async savePresets(presets) {
    try {
      await fs.writeFile(this.presetFile, JSON.stringify(presets, null, 2));
    } catch (error) {
      throw new Error(`Không thể lưu preset: ${error.message}`);
    }
  }



  // === HISTORY MANAGEMENT ===
  async loadHistory() {
    try {
      if (!await fs.pathExists(this.historyFile)) {
        return [];
      }
      const content = await fs.readFile(this.historyFile, 'utf8');
      return JSON.parse(content);
    } catch (error) {
      return [];
    }
  }

  async saveHistory(history) {
    try {
      await fs.outputFile(this.historyFile, JSON.stringify(history, null, 2));
    } catch (error) {
      throw new Error(`Không thể lưu lịch sử: ${error.message}`);
    }
  }

  async addToHistory(config, pipelineInfo) {
    const history = await this.loadHistory();

    // Chỉ lưu config (branch / buildType / buildTarget), không lưu pipeline variables
    const historyItem = {
      id: Date.now().toString(),
      pipelineId: pipelineInfo.id,
      pipelineUrl: pipelineInfo.url,
      config: config,
      timestamp: new Date().toISOString(),
      displayName: this.formatConfigText(config)
    };

    // Thêm vào đầu list và giữ tối đa 20 items
    history.unshift(historyItem);
    const limitedHistory = history.slice(0, 20);

    await this.saveHistory(limitedHistory);
  }

  // === MAIN FLOW ===
  async runMainFlow() {
    const choices = [
      { name: '🎯 Build thường (Chọn từng bước)', value: 'normal' },
      { name: '⚡ Build từ Preset', value: 'preset' },
      { name: '📚 Build từ Lịch sử', value: 'history' }
    ];

    while (true) {
      const result = await this.consoleHandler.promptWithNavigation({
        type: 'list',
        name: 'mode',
        message: 'Chọn chế độ build:',
        choices: choices,
        pageSize: 10,
        allowBack: false
      });

      if (result.action === Actions.EXIT) return;
      if (result.action === Actions.BACK) continue; // ở menu chính, Back sẽ hiển thị lại menu

      switch (result.value) {
        case 'normal': {
          const flowResult = await this.runInteractiveFlow();
          if (flowResult && flowResult.action === Actions.BACK) {
            continue; // quay lại menu mode
          }
          return;
        }
        case 'preset': {
          const flowResult = await this.runPresetFlow();
          if (flowResult && flowResult.action === Actions.BACK) {
            continue;
          }
          if (flowResult && flowResult.action === Actions.EXIT) {
            return;
          }
          return;
        }
        case 'history': {
          const flowResult = await this.runHistoryFlow();
          if (flowResult && flowResult.action === Actions.BACK) {
            continue;
          }
          if (flowResult && flowResult.action === Actions.EXIT) {
            return;
          }
          return;
        }
      }
    }
  }

  async runPresetFlow() {
    while (true) {
      const presets = await this.loadPresets();

      if (presets.length === 0) {
        console.log(chalk.yellow('📭 Chưa có preset nào. Hãy thêm preset vào build_preset.json (xem PRESET_GUIDE.md).'));
        return { action: Actions.BACK };
      }

      const choices = presets.map(preset => {
        // Hỗ trợ cả preset cũ (single config) và mới (multiple configs)
        if (preset.configs && preset.configs.length > 1) {
          const configsText = preset.configs.map(c => this.formatBuildTargetText(c)).join(', ');
          return {
            name: `⚡ ${preset.name} (${preset.configs[0].buildType} - [${configsText}])`,
            value: preset
          };
        } else {
          // Preset cũ chỉ có 1 config
          const config = preset.config || preset.configs[0];
          return {
            name: `⚡ ${preset.name} (${config.buildType} - ${this.formatBuildTargetText(config)})`,
            value: preset
          };
        }
      });

      const presetResult = await this.consoleHandler.promptWithNavigation({
        type: 'list',
        name: 'selectedPreset',
        message: 'Chọn preset để build:',
        choices: choices,
        pageSize: 10,
        allowBack: true
      });

      if (presetResult.action === Actions.EXIT) return { action: Actions.EXIT };
      if (presetResult.action === Actions.BACK) return { action: Actions.BACK };
      const selectedPreset = presetResult.value;

      // Hiển thị thông tin
      console.log(chalk.cyan('\n📍 Thông tin preset:'));
      console.log(chalk.gray(`   Tên: ${selectedPreset.name}`));

      // Hỗ trợ preset cũ và mới
      const rawConfigs = selectedPreset.configs || [selectedPreset.config];

      // Expand configs có buildTarget array thành multiple configs
      const expandedConfigs = this.expandConfigs(rawConfigs);

      console.log(chalk.cyan(`\n🚀 Sẽ trigger ${expandedConfigs.length} pipeline(s):`));
      expandedConfigs.forEach((config, index) => {
        console.log(chalk.gray(`   ${index + 1}. ${this.formatConfigText(config)}`));
      });

      const warningResult = await this.confirmLiveReleaseLogIfNeeded(expandedConfigs);
      if (warningResult.action === Actions.BACK) {
        continue;
      }

      const confirmResult = await this.consoleHandler.promptWithNavigation({
        type: 'list',
        name: 'confirmAction',
        message: `Xác nhận build với ${expandedConfigs.length} pipeline(s)?`,
        choices: [
          { name: Messages.CONFIRM_PRESET, value: Actions.CONFIRM }
        ],
        allowBack: true
      });

      if (confirmResult.action === Actions.EXIT) return { action: Actions.EXIT };
      if (confirmResult.action === Actions.BACK) continue; // quay về chọn preset
      if (confirmResult.value === Actions.CONFIRM) {
        await this.triggerMultiplePipelines(expandedConfigs);
        console.log(chalk.cyan('🔄 Quay về chọn preset để có thể build tiếp...'));
        await new Promise(resolve => setTimeout(resolve, 1500));
        continue;
      }
    }
  }

  async triggerMultiplePipelines(configs) {
    console.log(chalk.cyan(`\n🚀 Bắt đầu trigger ${configs.length} pipeline(s)...\n`));

    const results = [];

    for (let i = 0; i < configs.length; i++) {
      const config = this.toConfig(configs[i]);
      console.log(chalk.blue(`🔄 Pipeline ${i + 1}/${configs.length}: ${this.formatConfigText(config)}`));

      try {
        const gitHandler = await this.getGitHandler();
        const pipelineInfo = await gitHandler.triggerPipeline(config.branch, config);
        await this.addToHistory(config, pipelineInfo);
        results.push({ config, success: true, pipelineInfo });

        // Delay ngắn giữa các trigger
        if (i < configs.length - 1) {
          await new Promise(resolve => setTimeout(resolve, 1000));
        }
      } catch (error) {
        console.error(chalk.red(`❌ Lỗi khi trigger pipeline ${i + 1}: ${error.message}`));
        results.push({ config, success: false, error: error.message });
      }
    }

    // Hiển thị kết quả tổng hợp
    console.log(chalk.cyan('\n📈 Tổng hợp kết quả:'));
    const successful = results.filter(r => r.success);
    const failed = results.filter(r => !r.success);

    console.log(chalk.green(`✅ Thành công: ${successful.length}/${configs.length}`));
    if (failed.length > 0) {
      console.log(chalk.red(`❌ Thất bại: ${failed.length}/${configs.length}`));
    }
  }

  async runHistoryFlow() {
    while (true) {
      const history = await this.loadHistory();

      if (history.length === 0) {
        console.log(chalk.yellow('📭 Chưa có lịch sử build nào.'));
        return { action: Actions.BACK };
      }

      const choices = history.map(item => ({
        name: `🕒 ${item.displayName} (${new Date(item.timestamp).toLocaleDateString()})`,
        value: item
      }));

      const historyResult = await this.consoleHandler.promptWithNavigation({
        type: 'list',
        name: 'selectedHistory',
        message: 'Chọn config từ lịch sử để build lại:',
        choices: choices,
        pageSize: 10,
        allowBack: true
      });

      if (historyResult.action === Actions.EXIT) return { action: Actions.EXIT };
      if (historyResult.action === Actions.BACK) return { action: Actions.BACK };
      const selectedHistory = historyResult.value;

      // Hiển thị thông tin và xác nhận
      console.log(chalk.cyan('\n📍 Thông tin từ lịch sử:'));
      console.log(chalk.gray(`   Branch: ${selectedHistory.config.branch}`));
      console.log(chalk.gray(`   Build type: ${selectedHistory.config.buildType}`));
      console.log(chalk.gray(`   Build target: ${selectedHistory.config.buildTarget}`));
      console.log(chalk.gray(`   Build lần trước: ${new Date(selectedHistory.timestamp).toLocaleString()}`));
      if (selectedHistory.pipelineUrl) {
        console.log(chalk.gray(`   Pipeline URL: ${selectedHistory.pipelineUrl}`));
      }

      const config = this.toConfig(selectedHistory.config);
      const warningResult = await this.confirmLiveReleaseLogIfNeeded([config]);
      if (warningResult.action === Actions.BACK) {
        continue;
      }

      const confirmResult = await this.consoleHandler.promptWithNavigation({
        type: 'list',
        name: 'confirmAction',
        message: 'Xác nhận build lại với config này?',
        choices: [
          { name: Messages.CONFIRM_PRESET, value: Actions.CONFIRM }
        ],
        allowBack: true
      });

      if (confirmResult.action === Actions.EXIT) return { action: Actions.EXIT };
      if (confirmResult.action === Actions.BACK) continue; // quay về chọn history
      if (confirmResult.value === Actions.CONFIRM) {
        const gitHandler = await this.getGitHandler();
        const pipelineInfo = await gitHandler.triggerPipeline(config.branch, config);
        await this.addToHistory(config, pipelineInfo);
        console.log(chalk.cyan('🔄 Quay về chọn lịch sử để có thể build tiếp...'));
        await new Promise(resolve => setTimeout(resolve, 1500));
        continue;
      }
    }
  }

  // === HELPER METHODS ===
  /**
   * Config gọn để trigger / lưu lịch sử
   * @param {Object} source - state của flow, config preset hoặc lịch sử
   */
  toConfig(source) {
    return {
      branch: source.branch,
      buildType: source.buildType,
      buildTarget: source.buildTarget
    };
  }

  /**
   * Mở rộng configs có buildTarget là array thành nhiều config riêng lẻ
   * @param {Array} configs - Danh sách configs
   * @returns {Array} - Danh sách configs đã được mở rộng
   */
  expandConfigs(configs) {
    const expandedConfigs = [];

    for (const config of configs) {
      if (Array.isArray(config.buildTarget)) {
        // Nếu buildTarget là array, tạo config riêng cho từng target
        for (const target of config.buildTarget) {
          expandedConfigs.push({
            ...config,
            buildTarget: target
          });
        }
      } else {
        // Nếu buildTarget là string, giữ nguyên
        expandedConfigs.push(config);
      }
    }

    return expandedConfigs;
  }

  /**
   * Tạo text hiển thị cho preset với buildTarget có thể là array
   * @param {Object} config - Config object
   * @returns {string} - Text hiển thị
   */
  formatBuildTargetText(config) {
    if (Array.isArray(config.buildTarget)) {
      return `[${config.buildTarget.join(', ')}]`;
    }
    return config.buildTarget;
  }

  /**
   * Text 1 dòng của một config: `cdn-live - release/ios (main)`
   */
  formatConfigText(config) {
    return `${config.buildType} - ${this.formatBuildTargetText(config)} (${config.branch})`;
  }


}

// Chạy CLI (chỉ khi chạy trực tiếp, không chạy khi được import). So realpath để
// chạy qua bin / npm link (symlink) vẫn nhận ra.
function isMainModule() {
  try {
    return fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
  } catch (error) {
    return false;
  }
}

if (isMainModule()) {
  const cli = new IcaCITrigger();
  cli.run();
}

export default IcaCITrigger;

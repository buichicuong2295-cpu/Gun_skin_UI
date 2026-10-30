#!/usr/bin/env node

import fs from 'fs-extra';
import path from 'path';
import { fileURLToPath } from 'url';
import chalk from 'chalk';
import dotenv from 'dotenv';
import GitHandler, { BUILD_ROOT } from './GitHandler.js';

dotenv.config();

// Repo root = tools/gitlab-cli/../..
const toolDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolDir, '..', '..');

class IcaCIValidator {
  constructor() {
    this.baseDir = process.cwd();
    this.errors = [];
    this.warnings = [];
  }

  async run() {
    console.log(chalk.blue.bold('🔍 iCá Godot CI Validation Tool\n'));

    await this.validateEnvironment();
    await this.validateDependencies();
    await this.validateBuildStructure();
    await this.validateGitLabAccess();

    this.showResults();
  }

  async validateEnvironment() {
    console.log(chalk.cyan('📋 Kiểm tra Environment...'));

    // Check .env file
    if (!await fs.pathExists('.env')) {
      this.errors.push('Không tìm thấy file .env');
    } else {
      console.log(chalk.green('  ✅ File .env tồn tại'));
    }

    // Check required variables
    const requiredVars = ['ACCESS_TOKEN'];
    const optionalVars = ['GITLAB_PROJECT_ID', 'GITLAB_URL', 'ENABLE_RELEASE_LOG'];

    for (const varName of requiredVars) {
      if (!process.env[varName]) {
        this.errors.push(`Thiếu biến môi trường: ${varName}`);
      } else {
        console.log(chalk.green(`  ✅ ${varName} đã được set`));
      }
    }

    for (const varName of optionalVars) {
      if (!process.env[varName]) {
        this.warnings.push(`Biến tùy chọn chưa set: ${varName}`);
      } else {
        console.log(chalk.green(`  ✅ ${varName} đã được set`));
      }
    }
  }

  async validateDependencies() {
    console.log(chalk.cyan('\n📦 Kiểm tra Dependencies...'));

    try {
      const packageJson = await fs.readJson('package.json');
      console.log(chalk.green('  ✅ package.json hợp lệ'));

      if (!await fs.pathExists('node_modules')) {
        this.errors.push('Chưa cài đặt node_modules. Chạy: npm install');
      } else {
        console.log(chalk.green('  ✅ node_modules đã được cài đặt'));
      }

      // Check key dependencies
      const requiredDeps = ['inquirer', 'simple-git', 'axios', 'dotenv', 'fs-extra'];
      for (const dep of requiredDeps) {
        if (!packageJson.dependencies[dep]) {
          this.errors.push(`Thiếu dependency: ${dep}`);
        }
      }

    } catch (error) {
      this.errors.push('Lỗi đọc package.json');
    }
  }

  /**
   * Kiểm tra .build/ ở working copy local (CLI quét trên remote branch, đây chỉ để tham khảo).
   * Cùng điều kiện với GitHandler.isBuildableOs / tools/ci/generate_*_pipeline.sh.
   */
  async validateBuildStructure() {
    console.log(chalk.cyan('\n🏗️ Kiểm tra Build Structure (local)...'));

    const buildRoot = path.join(repoRoot, BUILD_ROOT);
    if (!await fs.pathExists(buildRoot)) {
      this.warnings.push(`Không tìm thấy thư mục ${BUILD_ROOT}/`);
      return;
    }

    const buildDirs = await fs.readdir(buildRoot);
    const validConfigs = [];

    for (const dirName of buildDirs) {
      const dirPath = path.join(buildRoot, dirName);
      const stat = await fs.stat(dirPath);

      if (!stat.isDirectory()) continue;

      const exists = relative => fs.pathExists(path.join(dirPath, relative));
      const supportedTypes = [];

      if (await exists('android/config.json') && await exists('android/icons')) supportedTypes.push('apk');

      if (await exists('ios/config.json')) {
        try {
          const config = await fs.readJson(path.join(dirPath, 'ios/config.json'));
          if (config.team_index !== undefined && config.team_index !== null && config.team_index !== '') {
            supportedTypes.push('ipa');
          }
        } catch (error) {
          this.warnings.push(`Lỗi đọc ios/config.json trong ${dirName}`);
        }
      }

      for (const os of ['android', 'ios']) {
        if (await exists(`${os}/config.json`) && await exists(`${os}/cdn.json`)) {
          supportedTypes.push(`cdn/${os}`);
        }
      }

      if (supportedTypes.length > 0) {
        validConfigs.push({ name: dirName, supportedTypes });
      } else {
        this.warnings.push(`${dirName}: thiếu android/ios config.json (không build được loại nào)`);
      }
    }

    if (validConfigs.length === 0) {
      this.errors.push('Không tìm thấy build configuration hợp lệ');
    } else {
      console.log(chalk.green(`  ✅ Tìm thấy ${validConfigs.length} build configurations hợp lệ:`));
      validConfigs.forEach(config => {
        console.log(chalk.blue(`    📁 ${config.name}: ${config.supportedTypes.join(', ')}`));
      });
    }
  }

  async validateGitLabAccess() {
    console.log(chalk.cyan('\n🔑 Kiểm tra GitLab Access...'));

    if (!process.env.ACCESS_TOKEN) {
      this.errors.push('Không có ACCESS_TOKEN để test GitLab access');
      return;
    }

    try {
      // Chỉ GET thông tin project, không gọi API thay đổi gì
      const gitHandler = new GitHandler();
      const project = await gitHandler.validateToken();
      console.log(chalk.green('  ✅ GitLab token hợp lệ'));
      console.log(chalk.green(`  ✅ Project: ${project.path_with_namespace} (ID: ${project.id})`));

    } catch (error) {
      this.errors.push(`GitLab access lỗi: ${error.message}`);
    }
  }

  showResults() {
    console.log(chalk.blue.bold('\n📊 Kết quả Validation:\n'));

    if (this.errors.length === 0) {
      console.log(chalk.green.bold('🎉 Tất cả kiểm tra PASSED! CLI sẵn sàng sử dụng.'));
      console.log(chalk.cyan('\n💡 Chạy CLI với: npm start'));
    } else {
      console.log(chalk.red.bold('❌ Có lỗi cần khắc phục:\n'));
      this.errors.forEach(error => {
        console.log(chalk.red(`  ❌ ${error}`));
      });
    }

    if (this.warnings.length > 0) {
      console.log(chalk.yellow.bold('\n⚠️ Cảnh báo:\n'));
      this.warnings.forEach(warning => {
        console.log(chalk.yellow(`  ⚠️ ${warning}`));
      });
    }

    console.log(chalk.cyan('\n🔧 Để khắc phục, chạy: npm run setup'));
  }
}

// Chạy validation (chỉ khi chạy trực tiếp)
function isMainModule() {
  try {
    return fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
  } catch (error) {
    return false;
  }
}

if (isMainModule()) {
  const validator = new IcaCIValidator();
  validator.run();
}

export default IcaCIValidator;

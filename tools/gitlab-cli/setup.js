#!/usr/bin/env node

import fs from 'fs-extra';
import path from 'path';
import chalk from 'chalk';
import inquirer from 'inquirer';
import dotenv from 'dotenv';
import { execSync } from 'child_process';
import { fileURLToPath } from 'url';

class IcaCISetup {
  constructor() {
    this.baseDir = process.cwd();
    this.envFile = path.join(this.baseDir, '.env');
    this.envExampleFile = path.join(this.baseDir, '.env.example');
  }

  async run() {
    console.log(chalk.blue.bold('🎮 iCá Godot CI CLI Setup Tool\n'));
    
    try {
      // Bước 1: Check dependencies
      await this.checkDependencies();
      
      // Bước 2: Setup environment
      await this.setupEnvironment();
      
      // Bước 3: Test configuration
      await this.testConfiguration();
      
      console.log(chalk.green.bold('\n✅ Setup hoàn tất! Bạn có thể chạy CLI với: npm start'));
      
    } catch (error) {
      console.error(chalk.red('\n❌ Lỗi setup:'), error.message);
      process.exit(1);
    }
  }

  async checkDependencies() {
    console.log(chalk.cyan('📦 Kiểm tra dependencies...'));
    
    try {
      // Check if package.json exists
      if (!await fs.pathExists('package.json')) {
        throw new Error('Không tìm thấy package.json');
      }

      // Check if node_modules exists
      if (!await fs.pathExists('node_modules')) {
        console.log(chalk.yellow('📥 Cài đặt dependencies...'));
        execSync('npm install', { stdio: 'inherit' });
      }

      console.log(chalk.green('✅ Dependencies OK'));
      
    } catch (error) {
      throw new Error(`Lỗi dependencies: ${error.message}`);
    }
  }

  async setupEnvironment() {
    console.log(chalk.cyan('\n⚙️ Cấu hình môi trường...'));
    
    // Copy .env.example nếu .env chưa tồn tại
    if (!await fs.pathExists(this.envFile)) {
      if (await fs.pathExists(this.envExampleFile)) {
        await fs.copy(this.envExampleFile, this.envFile);
        console.log(chalk.green('📄 Đã tạo file .env từ .env.example'));
      } else {
        await fs.writeFile(this.envFile, '# iCá Godot CI CLI Environment Variables\n');
        console.log(chalk.green('📄 Đã tạo file .env mới'));
      }
    }

    // Prompt for configuration
    await this.promptConfiguration();
  }

  async promptConfiguration() {
    console.log(chalk.cyan('\n📝 Cấu hình GitLab access...'));
    
    const questions = [
      {
        type: 'input',
        name: 'gitlabUrl',
        message: 'GitLab URL (Enter để dùng gitlab.zingplay.com):',
        default: 'https://gitlab.zingplay.com/api/v4'
      },
      {
        type: 'input',
        name: 'projectId',
        message: 'GitLab Project ID (Enter để auto-detect từ git remote ica/ica_client_gd):',
        default: ''
      },
      {
        type: 'confirm',
        name: 'setupToken',
        message: 'Bạn có muốn setup GitLab Personal Access Token ngay không?',
        default: true
      }
    ];

    const answers = await inquirer.prompt(questions);
    
    // Update .env file
    let envContent = await fs.readFile(this.envFile, 'utf8');
    
    if (answers.gitlabUrl && answers.gitlabUrl !== 'https://gitlab.zingplay.com/api/v4') {
      envContent = this.updateEnvVariable(envContent, 'GITLAB_URL', answers.gitlabUrl);
    }
    
    if (answers.projectId) {
      envContent = this.updateEnvVariable(envContent, 'GITLAB_PROJECT_ID', answers.projectId);
    }

    if (answers.setupToken) {
      console.log(chalk.cyan('\n🔑 Setup GitLab Personal Access Token:'));
      console.log('1. Đi tới GitLab → User Settings → Access Tokens');
      console.log('2. Tạo token mới với quyền: api, read_repository');
      console.log('3. Copy token và paste vào đây\n');

      const { token } = await inquirer.prompt([{
        type: 'password',
        name: 'token',
        message: 'GitLab Personal Access Token:',
        validate: input => input.length > 0 || 'Token không được để trống'
      }]);

      envContent = this.updateEnvVariable(envContent, 'ACCESS_TOKEN', token);
    }

    await fs.writeFile(this.envFile, envContent);
    console.log(chalk.green('✅ Đã cập nhật .env'));
  }

  updateEnvVariable(content, key, value) {
    const regex = new RegExp(`^${key}=.*$`, 'm');
    const newLine = `${key}=${value}`;
    
    if (regex.test(content)) {
      return content.replace(regex, newLine);
    } else {
      return content + `\n${newLine}`;
    }
  }

  async testConfiguration() {
    console.log(chalk.cyan('\n🧪 Test cấu hình...'));

    try {
      // Load environment (file .env vừa ghi)
      dotenv.config({ path: this.envFile, override: true });

      if (!process.env.ACCESS_TOKEN) {
        console.log(chalk.yellow('⚠️ Chưa có ACCESS_TOKEN, bạn có thể setup sau'));
        return;
      }

      // Chỉ gọi API đọc (GET), không trigger gì
      console.log(chalk.blue('🔍 Test CLI functionality...'));
      const { default: GitHandler } = await import('./GitHandler.js');
      const gitHandler = new GitHandler();

      // Test token validation
      const project = await gitHandler.validateToken();
      console.log(chalk.green(`✅ GitLab token hợp lệ (${project.path_with_namespace})`));

      // Test quét .build/ trên branch mặc định
      const defaultBranch = project.default_branch || 'main';
      const targets = await gitHandler.scanBuildTargets('apk-live', defaultBranch, true);
      console.log(chalk.green(`✅ Tìm thấy ${targets.length} build targets APK trên ${defaultBranch}`));

    } catch (error) {
      console.log(chalk.yellow(`⚠️ Test lỗi: ${error.message}`));
      console.log(chalk.blue('💡 Bạn có thể chạy CLI và setup thêm nếu cần'));
    }
  }
}

// Chạy setup (chỉ khi chạy trực tiếp)
function isMainModule() {
  try {
    return fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
  } catch (error) {
    return false;
  }
}

if (isMainModule()) {
  const setup = new IcaCISetup();
  setup.run();
}

export default IcaCISetup; 